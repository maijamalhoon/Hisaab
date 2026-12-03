import test from "node:test";
import assert from "node:assert/strict";
import { randomUUID } from "node:crypto";
import { B2D1ArchiveStore, assertArchiveStorage } from "../b2_d1_archive_store.mjs";
import { D1ControlStore } from "../../functions/_shared/d1_control_store.mjs";
import { handleControlRequest } from "../../../recovery/control/worker.mjs";
import { fixture, registryId, tokens } from "./support/control_fixture.mjs";
import { NativeB2 } from "./support/native_b2.mjs";
import { archiveLocation, hash, recoveryPolicy } from "../recovery_format.mjs";
import { publishArchive, publishIncremental, inspectArchive, allocateRestoreEpoch, pruneArchives } from "../recovery_archive.mjs";
import { open, seal } from "../service_backup.mjs";
import { readFileSync } from "node:fs";
import { deriveHealthKey } from "../../../recovery/control/health.mjs";
import { publishRecoveryHealth } from "../recovery_health.mjs";

const now = Date.parse("2026-12-03T08:00:00Z"), key = "7a".repeat(32);
const recoveryId = "synthetic-pilot", location = archiveLocation(recoveryId);
const name = (at = now) => location.owners + at + "-" + randomUUID() + ".hisaab-service";
const snapshot = () => ({ format: "hisaab-service-snapshot", version: 1,
  createdAt: new Date(now).toISOString(), spaces: [], receipts: [], revocations: [] });
function setup(t) {
  const controlFixture = fixture(t), native = new NativeB2();
  let clock = now;
  const client = (role = "archive") => new D1ControlStore({
    endpoint: "https://control.synthetic.workers.dev", role, token: tokens[role], recoveryId, registryId,
    fetch: (url, options) => handleControlRequest(new Request(url, options), controlFixture.env),
  });
  const make = (role = "archive") => new B2D1ArchiveStore({
    b2: native.client({ clock: () => clock }), control: client(role), key, recoveryId, clock: () => clock,
  });
  return { native, controlFixture, client, make, advance: value => clock = value };
}

test("B2/D1 publishes authenticated full archive and restores through exact version reference", async t => {
  const f = setup(t), store = f.make();
  assert.equal("assertUnversioned" in store, false);
  const result = await publishArchive({ store, key, recoveryId, snapshot: snapshot(), clock: () => now });
  assert.equal(result.status, "healthy");
  assert.equal(f.native.files.size, 1);
  const full = await inspectArchive({ store, key, recoveryId, now, full: true });
  assert.deepEqual(full.snapshot, snapshot());
  const refKey = location.prefix + "archive-refs/" + now + "-" + hash(Buffer.from(result.objectKey)) + ".hisaab-service";
  const remote = await f.client().get(refKey);
  assert.equal(open(Buffer.from(remote.bytes), key).ref.fileName, result.objectKey);
  const beforeDownloads = f.native.calls.filter(c => c.method === "b2_download_file_by_id").length;
  assert.ok((await store.head(result.objectKey)).bytes > 0);
  assert.equal(f.native.calls.filter(c => c.method === "b2_download_file_by_id").length, beforeDownloads);
});

test("B2/D1 independent health publication requires a full authenticated archive, not just an existing HEAD", async t => {
  const f = setup(t), store = f.make();
  f.controlFixture.db.db.exec(readFileSync(new URL("../../../recovery/control/health-schema.sql", import.meta.url), "utf8"));
  f.controlFixture.env.HISAAB_HEALTH_KEY = await deriveHealthKey(key, recoveryId, registryId);
  const observed = await publishArchive({ store, key, recoveryId, snapshot: snapshot(), clock: () => now });
  const before = f.native.calls.filter(c => c.method === "b2_download_file_by_id").length;
  await publishRecoveryHealth({ store, key, recoveryId, registryId, observed, clock: () => now });
  assert.equal(f.native.calls.filter(c => c.method === "b2_download_file_by_id").length, before + 1);
  assert.equal((await f.client("monitor").recoveryHealth()).ready, false);
  const saved = await store.readHealth();
  // Force a new full verification, then silently remove the actual provider
  // version while keeping its control HEAD/reference. No healthy report can be published.
  f.controlFixture.db.db.exec("DELETE FROM recovery_health");
  f.native.files.clear();
  await assert.rejects(publishRecoveryHealth({ store, key, recoveryId, registryId, observed, clock: () => now }));
  assert.equal(await store.readHealth(), null);
  assert.ok(saved);
});

test("B2/D1 concurrent immutable creation selects one reference; losing versions remain visible for retention", async t => {
  const f = setup(t), objectKey = name(), bytes = seal(snapshot(), key);
  const results = await Promise.allSettled([f.make(), f.make()].map(store => store.put(objectKey, bytes, { absent: true })));
  assert.equal(results.filter(r => r.status === "fulfilled").length, 1);
  assert.equal(results.filter(r => r.reason?.name === "PreconditionFailed").length, 1);
  assert.ok(f.native.files.size >= 1);
  const read = await f.make().get(objectKey);
  assert.deepEqual(read.bytes, bytes);
  await assert.rejects(f.make().put(objectKey, bytes, { etag: read.etag }));
  await assert.rejects(f.make().remove(objectKey));
});

test("B2/D1 changed-owner publication reuses exact IDs without owner downloads and full verification reconstructs data", async t => {
  const f = setup(t), store = f.make();
  const marker = { owner_id: "11111111-1111-4111-8111-111111111111", cursor: "1", receipt_count: "0", restore_epoch: 1 };
  const space = { owner_id: marker.owner_id, cursor: marker.cursor, restore_epoch: 1,
    state: { version: 1, amount: "9007199254740993" }, updated_at: new Date(now).toISOString() };
  const delta = (at, spaces) => ({ format: "hisaab-recovery-delta", version: 1,
    createdAt: new Date(at).toISOString(), markers: [marker], spaces, receipts: [], revocations: [] });
  const first = await publishIncremental({ store, key, recoveryId, clock: () => now,
    captureChanges: async () => delta(now, [space]) });
  assert.equal(first.changedOwners, 1);
  const ownerIds = new Set([...f.native.files.values()].filter(v => v.item.fileName.startsWith(location.owners))
    .map(v => v.item.fileId));
  const calls = f.native.calls.length, at = now + 60000;
  f.advance(at);
  const second = await publishIncremental({ store, key, recoveryId, clock: () => at,
    captureChanges: async () => delta(at, []) });
  assert.equal(second.reusedOwners, 1);
  assert.ok(!f.native.calls.slice(calls).some(call => call.method === "b2_download_file_by_id" &&
    ownerIds.has(call.url.searchParams.get("fileId"))));
  assert.deepEqual((await inspectArchive({ store, key, recoveryId, now: at, full: true })).snapshot.spaces, [space]);
});

test("B2/D1 retention deletes every version and orphan before removing its conditional reference", async t => {
  const f = setup(t), store = f.make(), objectKey = name(), bytes = seal(snapshot(), key);
  await store.put(objectKey, bytes, { absent: true });
  f.native.add(objectKey, bytes);
  f.native.add(objectKey, Buffer.alloc(0), "hide");
  f.native.add(objectKey, Buffer.alloc(0), "start");
  const orphan = name();
  f.native.add(orphan, bytes);
  f.native.pageSize = 1;
  f.advance(now + recoveryPolicy.retentionMs + 1);
  assert.equal(await pruneArchives({ store, recoveryId, now: now + recoveryPolicy.retentionMs + 1 }), 2);
  assert.equal(f.native.files.size, 0);
  assert.equal(await store.head(objectKey), null);
  assert.equal(await store.get(objectKey), null);
});

test("B2/D1 interrupted deletion retains reference and cannot report erasure while provider versions remain", async t => {
  const f = setup(t), store = f.make(), objectKey = name();
  await store.put(objectKey, seal(snapshot(), key), { absent: true });
  f.advance(now + recoveryPolicy.retentionMs + 1);
  f.native.retainDeleted = true;
  await assert.rejects(store.remove(objectKey));
  assert.ok(await store.get(objectKey));
  f.native.retainDeleted = false;
  await store.remove(objectKey);
  assert.equal(await store.get(objectKey), null);
});

test("B2/D1 missing/corrupt/wrong-project references fail rather than reading latest version by name", async t => {
  const f = setup(t), store = f.make(), objectKey = name();
  await store.put(objectKey, seal(snapshot(), key), { absent: true });
  const refKey = location.prefix + "archive-refs/" + now + "-" + hash(Buffer.from(objectKey)) + ".hisaab-service";
  const row = f.controlFixture.db.db.prepare("SELECT value FROM control_records WHERE key = ?").get(refKey);
  const decoded = open(Buffer.from(row.value, "base64"), key);
  decoded.recoveryId = "other-project";
  f.controlFixture.db.db.prepare("UPDATE control_records SET value = ? WHERE key = ?")
    .run(seal(decoded, key).toString("base64"), refKey);
  const reads = f.native.calls.length;
  await assert.rejects(store.get(objectKey));
  assert.equal(f.native.calls.length, reads);
  f.controlFixture.db.db.prepare("DELETE FROM control_records WHERE key = ?").run(refKey);
  assert.equal(await store.get(objectKey), null);
  assert.ok(await store.head(objectKey)); // Unreferenced is not erased.
});

test("B2/D1 control outage and wrong registry never become financial absence or fallback", async t => {
  const f = setup(t), store = f.make();
  f.controlFixture.db.unavailable = true;
  await assert.rejects(store.get(name()));
  assert.equal(f.native.calls.length, 0);
  await assert.rejects(assertArchiveStorage(store));
  const legacy = { assertUnversioned: async () => { throw Error("versioned S3"); },
    assertSafeStorage: async () => {} };
  await assert.rejects(assertArchiveStorage(legacy), /versioned S3/);
});

test("B2/D1 expired references are removed after provider lifecycle already erased all versions", async t => {
  const f = setup(t), store = f.make(), objectKey = name();
  await store.put(objectKey, seal(snapshot(), key), { absent: true });
  f.native.files.clear();
  f.advance(now + recoveryPolicy.retentionMs + 1);
  assert.equal(await pruneArchives({ store, recoveryId, now: now + recoveryPolicy.retentionMs + 1 }), 1);
  const refs = [];
  for await (const item of f.client().list(location.prefix + "archive-refs/")) refs.push(item);
  assert.equal(refs.length, 0);
});

test("B2/D1 restore epoch allocation uses separate operator role and remains monotonic", async t => {
  const f = setup(t), current = { ...snapshot(), createdAt: new Date().toISOString() };
  await assert.rejects(allocateRestoreEpoch({ store: f.make(), key, recoveryId, snapshot: current }));
  assert.equal(await allocateRestoreEpoch({ store: f.make("operator"), key, recoveryId, snapshot: current }), 2);
  assert.equal(await allocateRestoreEpoch({ store: f.make("operator"), key, recoveryId, snapshot: current }), 3);
});
