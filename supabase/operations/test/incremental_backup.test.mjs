import test from "node:test";
import assert from "node:assert/strict";
import { checkpointAge, open, recoveryPointAge } from "../service_backup.mjs";
import { execute, recoveryInspection } from "../recovery_worker.mjs";
import {
  archiveLocation,
  inspectArchive,
  publishArchive,
  publishIncremental,
  recoveryPolicy,
} from "../recovery_archive.mjs";
import { validateManifest } from "../incremental_backup.mjs";
import { MemoryStore } from "./support/memory_archive_store.mjs";

const key = "7a".repeat(32),
  recoveryId = "changed-pilot",
  now = Date.parse("2026-12-02T12:00:00Z");
const a = "11111111-1111-4111-8111-111111111111",
  b = "22222222-2222-4222-8222-222222222222";
const marker = (
  owner_id,
  cursor = "1",
  receipt_count = "1",
  restore_epoch = 1,
) => ({ owner_id, cursor, receipt_count, restore_epoch });
const space = (m) => ({
  owner_id: m.owner_id,
  cursor: m.cursor,
  restore_epoch: m.restore_epoch,
  state: { version: 1, sentinel: m.owner_id },
  updated_at: new Date(now).toISOString(),
});
const receipt = (owner_id, op_id = "first", status = "accepted") => ({
  owner_id,
  op_id,
  payload_hash: "a".repeat(64),
  result: { status },
  created_at: new Date(now).toISOString(),
});
const first = [marker(a), marker(b)];
function delta(
  at,
  markers = first,
  spaces = markers.map(space),
  receipts = markers.flatMap((m) =>
    m.receipt_count === "0" ? [] : [receipt(m.owner_id)]
  ),
  revocations = [],
) {
  return {
    format: "hisaab-recovery-delta",
    version: 1,
    createdAt: new Date(at).toISOString(),
    markers,
    spaces,
    receipts,
    revocations,
  };
}
const publish = (store, at, value, extra = {}) =>
  publishIncremental({
    store,
    key,
    recoveryId,
    clock: () => at,
    captureChanges: async () => value,
    ...extra,
  });
async function manifest(store) {
  const head = open(
    (await store.get(archiveLocation(recoveryId).head)).bytes,
    key,
  );
  return open((await store.get(head.objectKey)).bytes, key).manifest;
}
const inspect = (store, at) =>
  inspectArchive({ store, key, recoveryId, now: at, full: true });

test("unchanged checkpoints reuse authenticated owner objects without downloading financial payloads", async () => {
  const store = new MemoryStore();
  const initial = await publish(store, now, delta(now));
  assert.equal(initial.changedOwners, 2);
  const get = store.get.bind(store), downloads = [];
  store.get = async (k) => {
    downloads.push(k);
    return get(k);
  };
  const next = await publish(
    store,
    now + 60000,
    delta(now + 60000, first, [], []),
  );
  assert.equal(next.changedOwners, 0);
  assert.equal(next.reusedOwners, 2);
  assert.ok(next.uploadedBytes < initial.uploadedBytes);
  assert.ok(
    !downloads.some((k) => k.startsWith(archiveLocation(recoveryId).owners)),
  );
  const actual = (await inspect(store, now + 60000)).snapshot;
  assert.deepEqual(actual.spaces, first.map(space));
  assert.deepEqual(actual.receipts, first.map((m) => receipt(m.owner_id)));
  assert.equal(actual.createdAt, new Date(now + 60000).toISOString());
});

test("receipt-only review results cause a new owner capture even when the state cursor is unchanged", async () => {
  const store = new MemoryStore();
  await publish(store, now, delta(now));
  const reviewed = marker(a, "1", "2");
  const next = await publish(
    store,
    now + 60000,
    delta(now + 60000, [reviewed, first[1]], [space(reviewed)], [
      receipt(a),
      receipt(a, "reviewed", "review"),
    ]),
  );
  assert.equal(next.changedOwners, 1);
  assert.equal(next.reusedOwners, 1);
  const actual = (await inspect(store, now + 60000)).snapshot;
  assert.equal(actual.receipts.length, 3);
  assert.equal(
    actual.receipts.find((r) => r.op_id === "reviewed").result.status,
    "review",
  );
});

test("unchanged data refreshes weekly before owner expiry; retention deletes old chunks and roots", async () => {
  const store = new MemoryStore();
  await publish(store, now, delta(now));
  const original = (await manifest(store)).owners.map((ref) => ref.objectKey);
  for (let week = 1; week <= 4; week++) {
    const at = now + week * recoveryPolicy.ownerRefreshMs;
    assert.equal((await publish(store, at, delta(at))).changedOwners, 2);
  }
  const at = now + 30 * 86400000;
  const deleted = {
    owner_id: b,
    revoked_at: new Date(at).toISOString(),
    purge_due_at: new Date(at + 30 * 86400000).toISOString(),
    purged_at: null,
  };
  const latest = await publish(
    store,
    at,
    delta(at, [first[0]], [], [], [deleted]),
  );
  assert.equal(latest.reusedOwners, 1);
  assert.ok(latest.expiredRemoved >= 3);
  for (const objectKey of original) {
    assert.equal(await store.head(objectKey), null);
  }
  const snapshot = (await inspect(store, at)).snapshot;
  assert.deepEqual(snapshot.spaces.map((s) => s.owner_id), [a]);
  assert.deepEqual(snapshot.revocations, [deleted]);
});

test("missing or replaced referenced objects cannot publish a healthy checkpoint; full verification detects silent damage", async () => {
  const store = new MemoryStore();
  await publish(store, now, delta(now));
  const ref = (await manifest(store)).owners[0];
  const original = store.objects.get(ref.objectKey);
  store.objects.delete(ref.objectKey);
  await assert.rejects(
    publish(store, now + 60000, delta(now + 60000, first, [], [])),
  );
  store.objects.set(ref.objectKey, { ...original, etag: '"replaced"' });
  await assert.rejects(
    publish(store, now + 60000, delta(now + 60000, first, [], [])),
  );
  const damaged = Buffer.from(original.bytes);
  damaged[damaged.length - 1] ^= 1;
  store.objects.set(ref.objectKey, { ...original, bytes: damaged });
  await assert.rejects(inspect(store, now));
  assert.equal(
    (await inspectArchive({ store, key, recoveryId, now })).checkpoint,
    new Date(now).toISOString(),
  );
});

test("database rollback and incomplete capture fail closed; a freshly allocated greater epoch permits recovery", async () => {
  const store = new MemoryStore();
  await publish(store, now, delta(now));
  for (
    const bad of [
      marker(a, "0", "1"),
      marker(a, "1", "0"),
      marker(a, "2", "2", 0),
    ]
  ) {
    await assert.rejects(
      publish(
        store,
        now + 60000,
        delta(now + 60000, [bad, first[1]], [space(bad)]),
      ),
    );
  }
  const updated = marker(a, "2", "2");
  await assert.rejects(
    publish(
      store,
      now + 60000,
      delta(now + 60000, [updated, first[1]], [], []),
    ),
  );
  const recovered = marker(a, "0", "0", 2);
  assert.equal(
    (await publish(
      store,
      now + 60000,
      delta(now + 60000, [recovered, first[1]], [space(recovered)], []),
    )).changedOwners,
    1,
  );
});

test("failed owner/root writes, deletion verification and slow capture never advance latest", async () => {
  for (const kind of ["owners/", "snapshots/"]) {
    const store = new MemoryStore();
    await publish(store, now, delta(now));
    const put = store.put.bind(store);
    store.put = async (k, ...args) => {
      if (k.includes(kind)) throw Error("unavailable");
      return put(k, ...args);
    };
    const changed = marker(a, "2", "1");
    await assert.rejects(
      publish(
        store,
        now + 60000,
        delta(now + 60000, [changed, first[1]], [space(changed)], [receipt(a)]),
      ),
    );
    assert.equal(
      (await inspect(store, now)).checkpoint,
      new Date(now).toISOString(),
    );
  }
  const store = new MemoryStore();
  await publish(store, now, delta(now));
  let time = now + 60000;
  await assert.rejects(publish(store, time, delta(time, first, [], []), {
    clock: () => time,
    captureChanges: async () => {
      const value = delta(time, first, [], []);
      time += recoveryPolicy.warningAgeMs;
      return value;
    },
  }));
  const expired = `${archiveLocation(recoveryId).owners}${
    now - recoveryPolicy.retentionMs - 1
  }-00000000-0000-4000-8000-000000000001.hisaab-service`;
  await store.put(expired, Buffer.from("expired"), { absent: true });
  store.noDelete = true;
  await assert.rejects(
    publish(store, now + 60000, delta(now + 60000, first, [], [])),
  );
});

test("concurrent older publishers cannot overwrite a newer complete manifest", async () => {
  const store = new MemoryStore();
  await publish(store, now, delta(now));
  let release, entered;
  const gate = new Promise((r) => release = r),
    ready = new Promise((r) => entered = r);
  const old = publish(store, now + 60000, undefined, {
    captureChanges: async () => {
      entered();
      await gate;
      return delta(now + 60000, first, [], []);
    },
  });
  await ready;
  await publish(store, now + 120000, delta(now + 120000, first, [], []));
  release();
  await assert.rejects(old);
  assert.equal(
    (await inspect(store, now + 120000)).checkpoint,
    new Date(now + 120000).toISOString(),
  );
});

test("legacy full archives remain readable while a first segmented baseline is published", async () => {
  const store = new MemoryStore();
  const legacy = {
    format: "hisaab-service-snapshot",
    version: 1,
    createdAt: new Date(now).toISOString(),
    spaces: first.map(space),
    receipts: first.map((m) => receipt(m.owner_id)),
    revocations: [],
  };
  await publishArchive({
    store,
    key,
    recoveryId,
    snapshot: legacy,
    clock: () => now,
  });
  assert.deepEqual((await inspect(store, now)).snapshot, legacy);
  const rolledBack = marker(a, "0", "1");
  await assert.rejects(
    publish(
      store,
      now + 60000,
      delta(now + 60000, [rolledBack, first[1]], [
        space(rolledBack),
        space(first[1]),
      ]),
    ),
  );
  await publish(store, now + 60000, delta(now + 60000));
  await assert.rejects(
    publishArchive({
      store,
      key,
      recoveryId,
      snapshot: { ...legacy, createdAt: new Date(now + 120000).toISOString() },
      clock: () => now + 120000,
    }),
  );
  assert.equal((await inspect(store, now + 60000)).snapshot.spaces.length, 2);
  const data = await manifest(store);
  assert.throws(() =>
    validateManifest(
      { ...data, owners: [...data.owners, data.owners[0]] },
      recoveryId,
      now + 60000,
    )
  );
  assert.throws(() =>
    validateManifest(
      { ...data, recoveryId: "other-project" },
      recoveryId,
      now + 60000,
    )
  );
  assert.throws(() =>
    validateManifest(
      {
        ...data,
        owners: [{ ...data.owners[0], rawBytes: 512 * 1024 * 1024 + 1 }],
      },
      recoveryId,
      now + 60000,
    )
  );
});

test("an owner cannot disappear without a deletion record or be refreshed after deletion", async () => {
  const store = new MemoryStore();
  await publish(store, now, delta(now));
  await assert.rejects(
    publish(store, now + 60000, delta(now + 60000, [first[0]], [], [])),
  );
  await assert.rejects(
    publish(
      store,
      now + 60000,
      delta(now + 60000, first, [], [], [{ owner_id: b }]),
    ),
  );
  assert.equal((await inspect(store, now)).snapshot.spaces.length, 2);
});

test("explicit refresh repairs lost objects without resetting history or bypassing rollback checks", async () => {
  const store = new MemoryStore();
  await publish(store, now, delta(now));
  const lost = (await manifest(store)).owners[0].objectKey;
  store.objects.delete(lost);
  await publish(store, now + 60000, delta(now + 60000), { forceRefresh: true });
  assert.equal((await inspect(store, now + 60000)).snapshot.spaces.length, 2);
  const rolledBack = marker(a, "0", "1");
  await assert.rejects(
    publish(
      store,
      now + 120000,
      delta(now + 120000, [rolledBack, first[1]], [
        space(rolledBack),
        space(first[1]),
      ]),
      { forceRefresh: true },
    ),
  );
});

test("a delayed restore checks RPO at the verified incident while live checkpoint health stays overdue", () => {
  const current = Date.now(), incident = current - 24 * 3600000;
  const snapshot = {
    format: "hisaab-service-snapshot",
    version: 1,
    createdAt: new Date(incident - 15 * 60000).toISOString(),
    spaces: [],
    receipts: [],
    revocations: [],
  };
  assert.ok(checkpointAge(snapshot) > 24 * 3600000);
  assert.equal(
    recoveryPointAge(snapshot, {
      incidentAt: new Date(incident).toISOString(),
      now: current,
    }),
    15 * 60000,
  );
  const observed = { status: "overdue", checkpoint: snapshot.createdAt };
  const ready = recoveryInspection(
    observed,
    snapshot,
    new Date(incident).toISOString(),
  );
  assert.equal(ready.status, "recovery-ready");
  assert.equal(ready.liveCheckpointStatus, "overdue");
  assert.equal(observed.status, "overdue");
  assert.equal(
    recoveryInspection(observed, snapshot, undefined).status,
    "overdue",
  );
});

test("incorrect incident times, future checkpoints and a genuine RPO miss are rejected", () => {
  const current = Date.now(), incident = current - 24 * 3600000;
  const snapshot = {
    format: "hisaab-service-snapshot",
    version: 1,
    createdAt: new Date(incident - 2 * 3600000).toISOString(),
    spaces: [],
    receipts: [],
    revocations: [],
  };
  for (
    const incidentAt of [
      "yesterday",
      "2026-02-30T12:00:00Z",
      new Date(current + 120000).toISOString(),
      new Date(incident - 3 * 3600000).toISOString(),
    ]
  ) {
    assert.throws(() =>
      recoveryPointAge(snapshot, { incidentAt, now: current })
    );
  }
  assert.throws(() =>
    recoveryInspection(
      { status: "overdue" },
      snapshot,
      new Date(incident).toISOString(),
    )
  );
  assert.throws(() =>
    recoveryPointAge({
      ...snapshot,
      createdAt: new Date(current + 120000).toISOString(),
    }, { incidentAt: new Date(incident).toISOString(), now: current })
  );
});

test("incident recovery configuration cannot turn the actual live health command green", async () => {
  const store = new MemoryStore(), captured = Date.now() - 24 * 3600000;
  await publish(store, captured, delta(captured));
  const values = {
    HISAAB_SERVICE_BACKUP_KEY: key,
    HISAAB_RECOVERY_ID: recoveryId,
    HISAAB_INCIDENT_AT: new Date(captured + 15 * 60000).toISOString(),
  };
  const saved = Object.fromEntries(
    Object.keys(values).map((name) => [name, process.env[name]]),
  );
  Object.assign(process.env, values);
  try {
    const health = await execute("health", { storeFactory: () => store });
    assert.equal(health.status, "overdue");
    const verification = await execute("verify", { storeFactory: () => store });
    assert.equal(verification.status, "recovery-ready");
    assert.equal(verification.liveCheckpointStatus, "overdue");
  } finally {
    for (const [name, value] of Object.entries(saved)) {
      if (value === undefined) delete process.env[name];
      else process.env[name] = value;
    }
  }
});
