import assert from "node:assert/strict";
import { createHash, randomBytes, randomUUID } from "node:crypto";
import { spawn } from "node:child_process";
import { fileURLToPath } from "node:url";
import { D1ControlStore } from "../../supabase/functions/_shared/d1_control_store.mjs";
import { RevocationJournal } from "../../supabase/functions/_shared/revocation_journal.mjs";
import { installEdgeSecrets } from "./edge-secrets.mjs";
import { installHealthKey } from "./health-secrets.mjs";
import { installHealthSmtp } from "./smtp-secrets.mjs";

const roles = ["edge", "archive", "monitor", "operator"];
const recoveryId = "dbabgqndqrfsjusljmmo";
const registryId = "656a2090-8e8a-440e-83a9-cf3127cc5a66";
const endpoint = "https://hisaab-control.jamalarain186.workers.dev";
let phase = "input";
try {
  let input = "";
  for await (const chunk of process.stdin) {
    input += chunk;
    if (Buffer.byteLength(input) > 8192) throw Error();
  }
  const config = JSON.parse(input);
  input = "";
  assert.equal(config.format, "hisaab-control-keys-v1");
  assert.equal(config.recoveryId, recoveryId);
  assert.equal(config.registryId, registryId);
  assert.equal(config.endpoint, endpoint);
  assert.deepEqual(Object.keys(config.tokens).sort(), roles.slice().sort());
  const allKeys = [...Object.values(config.tokens), config.revocationKey];
  assert.equal(new Set(allKeys).size, 5);
  assert.ok(allKeys.every(key => /^[a-f0-9]{64}$/.test(key)));
  const action = process.argv[2];
  if (action === "prepare") {
    console.log(JSON.stringify({ status: "protected-control-prepared", recoveryId, registryId }));
  } else if (action === "install-hashes") {
    phase = "install-hashes";
    const hashes = Object.fromEntries(roles.map(role => [role,
      createHash("sha256").update(config.tokens[role]).digest("hex")]));
    // Only digests enter this pipe. Never put tokens into argv, logs or files.
    await new Promise((resolve, reject) => {
      const child = spawn(process.execPath, [
        fileURLToPath(new URL("./node_modules/wrangler/bin/wrangler.js", import.meta.url)),
        "secret", "put", "HISAAB_ROLE_HASHES", "--profile", "hisaab",
      ], { stdio: ["pipe", "ignore", "ignore"], windowsHide: true,
        env: { ...process.env, WRANGLER_SEND_METRICS: "false", WRANGLER_LOG: "error",
          CLOUDFLARE_AUTH_USE_KEYRING: "true" } });
      const timer = setTimeout(() => { child.kill(); reject(Error()); }, 45000);
      child.on("error", () => { clearTimeout(timer); reject(Error()); });
      child.on("close", code => { clearTimeout(timer); code === 0 ? resolve() : reject(Error()); });
      child.stdin.on("error", () => {});
      child.stdin.end(JSON.stringify(hashes));
    });
    console.log(JSON.stringify({ status: "control-hashes-installed", recoveryId, registryId }));
  } else if (action === "install-edge" || action === 'deploy-edge') {
    phase = "install-edge";
    console.log(JSON.stringify(await installEdgeSecrets(config,{deploy:action==='deploy-edge'})));
  } else if (action === "install-health") {
    phase = "install-health";
    console.log(JSON.stringify(await installHealthKey(config)));
  } else if (action === "install-health-smtp") {
    phase = "install-health-smtp";
    console.log(JSON.stringify(await installHealthSmtp(config)));
  } else if (action === "check-health" || action === "test-health-alert") {
    phase = action;
    const testAlert = action === "test-health-alert";
    const role = testAlert ? "operator" : "monitor";
    const response = await fetch(
      `${endpoint}/v1/${testAlert ? "health-alert-test" : "health"}`,
      {
        method: "POST",
        redirect: "error",
        signal: AbortSignal.timeout(15000),
        headers: {
          authorization: `Hisaab ${role}:${config.tokens[role]}`,
          "content-type": "application/json",
          "x-hisaab-recovery-id": recoveryId,
          "x-hisaab-registry-id": registryId,
        },
        body: "{}",
      },
    );
    if (!response.ok) throw Error();
    const health = await response.json();
    assert.ok(
      [
        "healthy",
        "warning",
        "overdue",
        "unavailable",
        "head_changed",
        "verification_required",
      ].includes(health.status),
    );
    if (testAlert) {
      assert.equal(health.relayAccepted, true);
      assert.equal(health.readinessUpdated, false);
      console.log(
        JSON.stringify({
          status: "health-alert-relay-accepted",
          at: new Date().toISOString(),
          healthStatus: health.status,
          inboxVerified: false,
          monitorActivated: false,
          readinessUpdated: false,
        }),
      );
    } else {
      assert.equal(health.format, "hisaab-monitor-v1");
      console.log(
        JSON.stringify({
          status: "observed-live-health",
          at: new Date().toISOString(),
          healthStatus: health.status,
          monitorFresh: health.monitorFresh === true,
          alertsReady: health.alertsReady === true,
          ready: health.ready === true,
        }),
      );
    }
  } else if (action === "probe") {
    const stores = Object.fromEntries(roles.map(role => [role, new D1ControlStore({
      endpoint, role, token: config.tokens[role], recoveryId, registryId,
    })]));
    try {
      phase = "role-inspection";
      for (const store of Object.values(stores)) await store.assertSafeStorage();
      const operator = new RevocationJournal({ store: stores.operator, key: config.revocationKey, recoveryId });
      phase = "journal-initialization";
      await operator.initialize();
      const edge = new RevocationJournal({ store: stores.edge, key: config.revocationKey, recoveryId });
      const unknownOwner = randomUUID();
      assert.equal(await edge.get(unknownOwner), null);
      phase = "encrypted-reference";
      const key = `hisaab/${recoveryId}/archive-refs/${Date.now()}-${randomBytes(32).toString("hex")}.hisaab-service`;
      const encrypted = await operator.encode({ format: "hisaab-disposable-control-probe", nonce: randomUUID() });
      let created = false;
      try {
        await stores.archive.put(key, encrypted, { absent: true }); created = true;
        const remote = await stores.monitor.get(key);
        assert.deepEqual(remote.bytes, encrypted);
        assert.equal((await operator.decodeEnvelope(remote.bytes)).format, "hisaab-disposable-control-probe");
        await assert.rejects(stores.archive.put(key, encrypted, { absent: true }), { name: "PreconditionFailed" });
        await assert.rejects(stores.archive.remove(key, { etag: randomUUID() }), { name: "PreconditionFailed" });
        await assert.rejects(stores.monitor.put(key, encrypted, { absent: true }));
        await assert.rejects(stores.edge.get(key));
        await stores.archive.remove(key, { etag: remote.etag }); created = false;
        assert.equal(await stores.monitor.get(key), null);
      } finally {
        if (created) {
          const remaining = await stores.archive.get(key);
          if (remaining) await stores.archive.remove(key, { etag: remaining.etag });
        }
      }
      phase = "identity-failure";
      const wrong = new D1ControlStore({ endpoint, role: "monitor", token: config.tokens.monitor,
        recoveryId, registryId: randomUUID() });
      try { await assert.rejects(wrong.get(`hisaab/${recoveryId}/latest.hisaab-service`)); }
      finally { wrong.close(); }
      const exported = await new RevocationJournal({ store: stores.archive, key: config.revocationKey, recoveryId }).export();
      assert.equal(exported.revocations.length, 0);
      console.log(JSON.stringify({ status: "verified-live-control", at: new Date().toISOString(), endpoint,
        recoveryId, registryId, rolesVerified: roles, journalReady: true, revocations: 0,
        checks: ["encrypted-reference-readback", "duplicate-create-rejected", "stale-delete-rejected",
          "monitor-write-denied", "edge-reference-denied", "wrong-registry-fails-closed", "probe-removed"],
        financialDataUploaded: false, hostedCpuMeasured: false }));
    } finally { Object.values(stores).forEach(store => store.close()); }
  } else throw Error();
} catch {
  console.log(JSON.stringify({ status: "protected-control-failed", phase }));
  process.exitCode = 1;
}
