import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import test from "node:test";
import {
  deriveHealthKey,
  healthStatus,
  openHealth,
  sealHealth,
} from "../../../recovery/control/health.mjs";
import {
  executeHealth,
  runHealthTick,
} from "../../../recovery/control/health-worker.mjs";
import { publishRecoveryHealth } from "../recovery_health.mjs";
import {
  fixture,
  head,
  registryId,
  value as opaque,
} from "./support/control_fixture.mjs";

const recoveryId = "synthetic-pilot", key = "a".repeat(64);
const now = Date.parse("2026-12-03T12:00:00.000Z");
const iso = (time) => new Date(time).toISOString();
const etag = "00000000-0000-4000-8000-000000000123";
const report = (extra = {}) => ({
  format: "hisaab-health-v1",
  recoveryId,
  registryId,
  headEtag: etag,
  checkpoint: iso(now),
  retentionVerifiedAt: iso(now),
  fullVerifiedAt: iso(now),
  ...extra,
});
const context = (f) => ({
  db: f.db,
  recoveryId,
  registryId,
  prefix: `hisaab/${recoveryId}/`,
});
async function setup(t) {
  const f = fixture(t);
  f.db.db.exec(
    readFileSync(
      new URL("../../../recovery/control/health-schema.sql", import.meta.url),
      "utf8",
    ),
  );
  f.env.HISAAB_HEALTH_KEY = await deriveHealthKey(key, recoveryId, registryId);
  f.env.HISAAB_HEALTH_MONITOR_ENABLED = "true";
  await f.request("create", { key: head, value: opaque() });
  f.db.db.prepare("UPDATE control_records SET etag=? WHERE key=?").run(
    etag,
    head,
  );
  return f;
}

test("health key is purpose/registry isolated and envelopes reject corruption and financial fields", async () => {
  const healthKey = await deriveHealthKey(key, recoveryId, registryId);
  assert.notEqual(healthKey, key);
  assert.notEqual(
    healthKey,
    await deriveHealthKey(key, "other-project", registryId),
  );
  assert.notEqual(
    healthKey,
    await deriveHealthKey(
      key,
      recoveryId,
      "00000000-0000-4000-8000-000000000002",
    ),
  );
  const encrypted = await sealHealth(report(), healthKey, now);
  assert.deepEqual(
    await openHealth(encrypted, healthKey, recoveryId, registryId, now),
    report(),
  );
  await assert.rejects(openHealth(encrypted, key, recoveryId, registryId, now));
  await assert.rejects(
    openHealth(encrypted, healthKey, "other-project", registryId, now),
  );
  const bytes = Buffer.from(encrypted, "base64");
  bytes[20] ^= 1;
  await assert.rejects(
    openHealth(
      bytes.toString("base64"),
      healthKey,
      recoveryId,
      registryId,
      now,
    ),
  );
  await assert.rejects(sealHealth(report({ owners: [] }), healthKey, now));
  await assert.rejects(
    sealHealth(report({ checkpoint: iso(now + 60001) }), healthKey, now),
  );
});

test("health uses real current time, exact 45/60 minute boundaries and a weekly full verification", () => {
  assert.equal(healthStatus(report(), etag, now), "healthy");
  assert.equal(healthStatus(report(), etag, now + 2700000), "warning");
  assert.equal(healthStatus(report(), etag, now + 3600000), "overdue");
  assert.equal(
    healthStatus(report({ fullVerifiedAt: null }), etag, now),
    "verification_required",
  );
  assert.equal(
    healthStatus(
      report({ fullVerifiedAt: iso(now - 7 * 86400000) }),
      etag,
      now,
    ),
    "verification_required",
  );
  assert.equal(
    healthStatus(report(), "00000000-0000-4000-8000-000000000002", now),
    "head_changed",
  );
  assert.throws(() =>
    healthStatus(report({ retentionVerifiedAt: iso(now - 1) }), etag, now)
  );
});

test("health publication is archive-only, bound to current head and cannot claim monitoring/alert readiness", async (t) => {
  const f = await setup(t);
  // Live endpoint validation uses actual time; synthetic report timestamps stay in the past.
  const value = await sealHealth(report(), f.env.HISAAB_HEALTH_KEY, now);
  assert.equal(
    (await f.request("health-publish", { value }, "monitor")).status,
    403,
  );
  assert.equal((await f.request("health", {}, "edge")).status, 403);
  assert.equal((await f.request("health-publish", { value })).status, 200);
  assert.equal((await f.request("health-read", {}, "monitor")).status, 200);
  let observed = await (await f.request("health", {}, "monitor")).json();
  assert.equal(observed.ready, false);
  assert.equal(observed.monitorFresh, false);
  assert.equal(observed.alertsReady, false);
  f.db.db.prepare("UPDATE control_records SET etag=? WHERE key=?")
    .run("00000000-0000-4000-8000-000000000002", head);
  assert.equal((await f.request("health-publish", { value })).status, 412);
  assert.equal(
    f.db.db.prepare("SELECT value FROM recovery_health").get().value,
    value,
  );
  f.env.HISAAB_REGISTRY_ID = "00000000-0000-4000-8000-000000000002";
  assert.equal((await f.request("health-read", {})).status, 503);
});

test("independent ticks fail closed for absent/corrupt/head-changed/quota states and stale schedules", async (t) => {
  const f = await setup(t), config = context(f);
  assert.deepEqual(await runHealthTick(config, f.env, now), {
    status: "unavailable",
    alertsReady: false,
  });
  const value = await sealHealth(report(), f.env.HISAAB_HEALTH_KEY, now);
  await f.request("health-publish", { value });
  assert.equal(
    (await runHealthTick(config, f.env, now + 2700000)).status,
    "warning",
  );
  assert.equal(
    (await runHealthTick(config, f.env, now + 3600000)).status,
    "overdue",
  );
  await runHealthTick(config, f.env, now); // Late old invocation cannot overwrite.
  assert.equal(
    f.db.db.prepare("SELECT status FROM recovery_monitor").get().status,
    "overdue",
  );
  f.db.db.prepare("UPDATE recovery_health SET value=?").run(
    opaque("broken".repeat(10)),
  );
  assert.equal(
    (await runHealthTick(config, f.env, now + 3600001)).status,
    "unavailable",
  );
  f.db.unavailable = true;
  await assert.rejects(runHealthTick(config, f.env, now));
  assert.equal((await f.request("health", {}, "monitor")).status, 503);
});

test("alerts require acknowledged delivery; concurrent ticks deduplicate, failed delivery retries and recovery is sent", async (t) => {
  const f = await setup(t), config = context(f);
  await f.request("health-publish", {
    value: await sealHealth(report(), f.env.HISAAB_HEALTH_KEY, now),
  });
  f.env.HISAAB_HEALTH_ALERT_URL = "https://owner-alert.example/hisaab";
  f.env.HISAAB_HEALTH_ALERT_TOKEN = "b".repeat(64);
  let calls = [];
  const failed = async (url, init) => {
    calls.push(JSON.parse(init.body));
    return new Response("", { status: 503 });
  };
  await assert.rejects(runHealthTick(config, f.env, now, failed));
  assert.equal(
    f.db.db.prepare("SELECT alert_ok FROM recovery_monitor").get().alert_ok,
    0,
  );
  const delivered = async (url, init) => {
    assert.equal(init.redirect, "error");
    assert.ok(init.headers["idempotency-key"]);
    calls.push(JSON.parse(init.body));
    return new Response(null, { status: 204 });
  };
  await Promise.all([
    runHealthTick(config, f.env, now + 300000, delivered),
    runHealthTick(config, f.env, now + 300000, delivered),
  ]);
  assert.equal(calls.length, 2); // failed first attempt and one retry, no duplicate.
  assert.equal(
    f.db.db.prepare("SELECT alert_ok FROM recovery_monitor").get().alert_ok,
    1,
  );
  const statusAt = async (time) =>
    (await executeHealth("health", {}, "monitor", config, f.env, time)).json();
  assert.equal((await statusAt(now + 300000)).ready, true);
  assert.equal((await statusAt(now + 900001)).ready, false); // Cron stopped.
  f.env.HISAAB_HEALTH_MONITOR_ENABLED = "false";
  assert.equal((await statusAt(now + 300000)).ready, false);
  f.env.HISAAB_HEALTH_MONITOR_ENABLED = "true";
  f.env.HISAAB_HEALTH_ALERT_URL = "https://owner-alert.example/changed";
  assert.equal((await statusAt(now + 300000)).alertsReady, false); // New destination needs readback.
  await runHealthTick(config, f.env, now + 600000, delivered);
  await runHealthTick(config, f.env, now + 2700000, delivered);
  assert.equal(calls.at(-1).status, "warning");
  const next = report({
    checkpoint: iso(now + 2800000),
    retentionVerifiedAt: iso(now + 2800000),
  });
  f.db.db.prepare("UPDATE recovery_health SET value=?").run(
    await sealHealth(next, f.env.HISAAB_HEALTH_KEY, now + 2800000),
  );
  await runHealthTick(config, f.env, now + 2800000, delivered);
  assert.equal(calls.at(-1).status, "healthy");
  assert.deepEqual(Object.keys(calls.at(-1)).sort(), [
    "checkedAt",
    "event",
    "status",
  ]);
});

test("explicit alert test is operator-only, uses actual status and never manufactures scheduled freshness or readiness", async (t) => {
  const f = await setup(t), config = context(f);
  for (const role of ["edge", "archive", "monitor"]) {
    assert.equal((await f.request("health-alert-test", {}, role)).status, 403);
  }
  f.env.HISAAB_HEALTH_ALERT_URL = "https://owner-alert.example/test";
  f.env.HISAAB_HEALTH_ALERT_TOKEN = "b".repeat(64);
  let calls = 0;
  const response = await executeHealth(
    "health-alert-test",
    {},
    "operator",
    config,
    f.env,
    now,
    async (_, init) => {
      calls++;
      assert.equal(JSON.parse(init.body).status, "unavailable"); // No real archive exists.
      return new Response(null, { status: 204 });
    },
  );
  assert.equal(calls, 1);
  assert.deepEqual(await response.json(), {
    relayAccepted: true,
    status: "unavailable",
    inboxVerified: false,
    monitorActivated: false,
    readinessUpdated: false,
  });
  assert.equal(
    f.db.db.prepare("SELECT count(*) AS n FROM recovery_monitor").get().n,
    0,
  );
  assert.equal(
    (await (await f.request("health", {}, "monitor")).json()).ready,
    false,
  );
});

test("publisher performs actual full archive verification at bootstrap/weekly, preserves proof between captures and rejects altered readback", async () => {
  const healthKey = await deriveHealthKey(key, recoveryId, registryId);
  let stored = null, full = 0, time = now;
  const store = {
    readHealth: async () => stored,
    publishHealth: async (value) => {
      stored = value;
    },
  };
  const observed = {
    headEtag: etag,
    checkpoint: iso(now),
    retentionVerifiedAt: iso(now),
  };
  const inspect = async (options) => {
    assert.equal(options.full, true);
    full++;
    return observed;
  };
  const options = {
    store,
    key,
    recoveryId,
    registryId,
    observed,
    clock: () => time,
    inspect,
  };
  await publishRecoveryHealth(options);
  assert.equal(full, 1);
  time += 900000;
  await publishRecoveryHealth(options);
  assert.equal(full, 1);
  assert.equal(
    (await openHealth(stored, healthKey, recoveryId, registryId, time))
      .fullVerifiedAt,
    iso(now),
  );
  time = now + 7 * 86400000 - 3600000;
  await publishRecoveryHealth(options);
  assert.equal(full, 2);
  store.readHealth = async () => "broken";
  await assert.rejects(publishRecoveryHealth(options));
});
