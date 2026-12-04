import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs/promises";
import os from "node:os";
import path from "node:path";
import { spawnSync } from "node:child_process";
import { fileURLToPath } from "node:url";
import {
  captureSettings,
  stageCaptureSettings,
  verifyCaptureArchive,
} from "../capture-settings.mjs";

const config = () => ({
  format: "hisaab-capture-settings-v1",
  recoveryId: "dbabgqndqrfsjusljmmo",
  registryId: "656a2090-8e8a-440e-83a9-cf3127cc5a66",
  endpoint: "https://hisaab-control.jamalarain186.workers.dev",
  archiveKey: "a".repeat(64),
  revocationKey: "b".repeat(64),
  archiveToken: "c".repeat(64),
  b2: {
    accountId: "69a1f9a5824a",
    bucketId: "56292af1efb93aa5a822041a",
    keyId: "synthetic-writer",
    applicationKey: "synthetic-private-b2-key",
    prefix: "hisaab/dbabgqndqrfsjusljmmo/",
    expiresAt: Date.now() + 86400000,
  },
});

test("full verification emits only operational counts and keeps stale status", async () => {
  const privateOwner = "private-owner-must-not-be-printed";
  const now = new Date().toISOString();
  const result = await verifyCaptureArchive(config(), {
    read: async () => ({
      observed: {
        status: "overdue",
        checkpoint: now,
        expiresAt: now,
        ageSeconds: 4000,
        objectKey: "private-object-name",
        headEtag: "private-provider-reference",
        snapshot: {
          format: "hisaab-service-snapshot",
          version: 1,
          spaces: [{
            owner_id: privateOwner,
            state: { private: "financial-record" },
          }],
          receipts: [{ owner_id: privateOwner }],
          revocations: [],
        },
      },
      currentJournal: {
        format: "hisaab-service-snapshot",
        version: 1,
        createdAt: now,
        revocations: [{ owner_id: privateOwner }],
      },
    }),
  });
  assert.equal(result.checkpointStatus, "overdue");
  assert.equal(result.owners, 1);
  assert.equal(result.receipts, 1);
  assert.equal(result.currentRevocations, 1);
  assert.equal(result.restoreCompleted, false);
  assert.equal(result.remoteStateWritten, false);
  assert.equal(result.databaseContacted, false);
  assert.ok(
    !/private|financial-record|objectKey|headEtag/.test(JSON.stringify(result)),
  );
});

test("full verification rejects invalid scope before contacting providers and invalid reports", async () => {
  const input = config();
  input.b2.prefix = "another-project/";
  let contacted = false;
  await assert.rejects(verifyCaptureArchive(input, {
    read: async () => {
      contacted = true;
    },
  }));
  assert.equal(contacted, false);
  await assert.rejects(verifyCaptureArchive(config(), {
    read: async () => ({ observed: { status: "healthy" }, currentJournal: {} }),
  }));
});
async function fixture(t) {
  const directory = await fs.mkdtemp(
    path.join(os.tmpdir(), "hisaab-capture-stage-"),
  );
  t.after(async () => {
    assert.ok(
      path.resolve(directory).startsWith(path.resolve(os.tmpdir()) + path.sep),
    );
    await fs.rm(directory, { recursive: true, force: true });
  });
  const rows = ["production", "preview"].map((target) => ({
    key: "HISAAB_ARCHIVE_DATABASE_PASSWORD",
    type: "sensitive",
    target: [target],
  }));
  let project = {
    id: "prj_S8JpvQdNyBIpr76eXEoup7l7ie7u",
    owner: { slug: "jimmythings" },
    rootDirectory: "recovery/job",
    nodeVersion: "24.x",
  };
  const calls = [];
  const publicValues = new Map();
  let loseAck;
  const run = async (args, value) => {
    if (args[0] === "project") return JSON.stringify(project);
    if (args[1] === "list") return JSON.stringify({ envs: rows });
    if (args[1] === "run") {
      const target = args[args.indexOf("--environment") + 1];
      const expected = JSON.parse(
        Buffer.from(args.at(-1), "base64").toString(),
      );
      for (const [key, expectedValue] of Object.entries(expected)) {
        assert.ok(!Object.keys(captureSettings(config()).secret).includes(key));
        const row = rows.find((r) =>
          r.key === key && r.target.includes(target)
        );
        const actual = publicValues.has(`${target}:${key}`)
          ? publicValues.get(`${target}:${key}`)
          : row?.value;
        assert.equal(actual, expectedValue);
      }
      return JSON.stringify({ status: "verified-public-capture-config" });
    }
    assert.equal(args[1], "add");
    assert.ok(!args.includes("--force") && !args.includes("--value"));
    assert.ok(!args.includes(value));
    const key = args[2], type = args[args.indexOf("--type") + 1];
    calls.push({ key, type });
    for (const target of args[args.indexOf("--environment") + 1].split(",")) {
      rows.push({
        key,
        type: type === "secret" ? "sensitive" : "encrypted",
        visibility: type,
        target: [target],
        ...(type === "config" ? { value: "provider-config-ciphertext" } : {}),
      });
      if (type === "config") publicValues.set(`${target}:${key}`, value);
    }
    if (key === loseAck) {
      loseAck = undefined;
      throw Error("synthetic-private-provider-error");
    }
    return "{}";
  };
  return {
    directory,
    rows,
    calls,
    run,
    inspect: async () => {},
    wrongProject() {
      project = { ...project, id: "foreign" };
    },
    lose(key) {
      loseAck = key;
    },
  };
}

test("staging requires exact project/role-scoped material and cannot accept operator or database credentials", async (t) => {
  const f = await fixture(t), input = config();
  for (
    const changed of [
      { operatorPassword: "never-send" },
      { tokens: { operator: "never-send" } },
      { recoveryId: "foreign" },
      { b2: { ...input.b2, prefix: "other/" } },
      { b2: { ...input.b2, expiresAt: Date.now() - 1 } },
    ]
  ) {
    assert.throws(() => captureSettings({ ...input, ...changed }));
  }
  f.wrongProject();
  await assert.rejects(stageCaptureSettings(input, f));
  assert.equal(f.calls.length, 0);
});

test("staging sends secrets only over private stdin, preserves the owner password and keeps capture disabled", async (t) => {
  const f = await fixture(t), input = config();
  const result = await stageCaptureSettings(input, f);
  assert.equal(result.status, "capture-settings-staged");
  assert.equal(result.variablesAdded, 17);
  assert.equal(result.captureEnabled, false);
  assert.equal(result.deploymentRequested, false);
  assert.equal(result.databasePasswordRead, false);
  assert.ok(!f.calls.some((c) => c.key === "HISAAB_ARCHIVE_DATABASE_PASSWORD"));
  assert.ok(!JSON.stringify(result).includes(input.archiveKey));
  const before = f.calls.length;
  assert.equal((await stageCaptureSettings(input, f)).resumed, true);
  assert.equal(f.calls.length, before);
  await assert.rejects(
    stageCaptureSettings({ ...input, archiveKey: "d".repeat(64) }, f),
  );
});

test("lost creation acknowledgement reconciles the original intent without rewriting secrets", async (t) => {
  const f = await fixture(t), input = config();
  f.lose("HISAAB_SERVICE_BACKUP_KEY");
  await assert.rejects(stageCaptureSettings(input, f));
  assert.equal((await stageCaptureSettings(input, f)).resumed, true);
  assert.equal(
    f.calls.filter((c) => c.key === "HISAAB_SERVICE_BACKUP_KEY").length,
    1,
  );
});

test("missing owner Secret, unknown existing credentials, enabled capture and provider preflight failures stop staging", async (t) => {
  for (const fault of ["password", "unknown", "enabled", "preflight"]) {
    const f = await fixture(t), input = config();
    if (fault === "password") f.rows[0].type = "plain";
    if (fault === "unknown") {
      f.rows.push({
        key: "HISAAB_SERVICE_BACKUP_KEY",
        target: ["production"],
        type: "sensitive",
      });
    }
    if (fault === "enabled") {
      f.rows.push({
        key: "HISAAB_CAPTURE_ENABLED",
        target: ["production"],
        type: "plain",
        value: "true",
      });
    }
    if (fault === "preflight") {
      f.inspect = async () => {
        throw Error("synthetic-private-preflight");
      };
    }
    await assert.rejects(stageCaptureSettings(input, f));
    assert.equal(f.calls.length, 0);
  }
});

test("capture settings CLI never reflects malformed/oversized private material", () => {
  const marker = "synthetic-private-never-print";
  for (
    const input of [JSON.stringify({ secret: marker }), marker.repeat(1000)]
  ) {
    const result = spawnSync(process.execPath, [
      fileURLToPath(new URL("../capture-settings-cli.mjs", import.meta.url)),
      "--validate",
    ], { input, encoding: "utf8", timeout: 10000 });
    assert.ifError(result.error);
    assert.equal(result.status, 1);
    assert.equal(result.stderr, "");
    assert.ok(!result.stdout.includes(marker));
    assert.equal(JSON.parse(result.stdout).secretValuesIncluded, false);
  }
});

test("input-only validation works in a fresh checkout with no provider or pg packages", async (t) => {
  const f = await fixture(t);
  for (const name of ["capture-settings-cli.mjs", "capture-settings.mjs"]) {
    await fs.copyFile(
      fileURLToPath(new URL(`../${name}`, import.meta.url)),
      path.join(f.directory, name),
    );
  }
  const result = spawnSync(process.execPath, [
    path.join(f.directory, "capture-settings-cli.mjs"),
    "--validate",
  ], { input: JSON.stringify(config()), encoding: "utf8", timeout: 10000 });
  assert.ifError(result.error);
  assert.equal(result.status, 0, result.stderr);
  assert.equal(JSON.parse(result.stdout).providerContacted, false);
});

test("public readback cannot access Secret fields, prints no values and rejects mismatches", () => {
  const child = fileURLToPath(
    new URL("../read-capture-config.mjs", import.meta.url),
  );
  for (
    const expected of [{ HISAAB_CAPTURE_ENABLED: "false" }, {
      HISAAB_CAPTURE_ENABLED: "true",
    }, { HISAAB_ARCHIVE_DATABASE_PASSWORD: "synthetic-private-password" }]
  ) {
    const result = spawnSync(process.execPath, [
      child,
      Buffer.from(JSON.stringify(expected)).toString("base64"),
    ], {
      encoding: "utf8",
      env: { ...process.env, HISAAB_CAPTURE_ENABLED: "false" },
    });
    assert.ifError(result.error);
    assert.equal(
      result.status,
      expected.HISAAB_CAPTURE_ENABLED === "false" ? 0 : 1,
    );
    assert.equal(result.stderr, "");
    assert.equal(JSON.parse(result.stdout).secretValuesRead, false);
    assert.ok(!result.stdout.includes("synthetic-private-password"));
  }
});
