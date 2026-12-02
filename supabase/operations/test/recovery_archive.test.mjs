import test from "node:test";
import assert from "node:assert/strict";
import { createCipheriv, randomBytes } from "node:crypto";
import { checkpointAge, open, seal } from "../service_backup.mjs";
import {
  allocateRestoreEpoch,
  archiveLocation,
  inspectArchive,
  publishArchive,
  recoveryPolicy,
} from "../recovery_archive.mjs";
import { serve } from "../recovery_worker.mjs";

const key = "7a".repeat(32), recoveryId = "synthetic-pilot";
const now = Date.parse("2026-12-02T12:00:00Z");
const snapshot = (at = now, extra = {}) => ({
  format: "hisaab-service-snapshot",
  version: 1,
  createdAt: new Date(at).toISOString(),
  spaces: [],
  receipts: [],
  revocations: [],
  ...extra,
});
class MemoryStore {
  objects = new Map();
  revision = 0;
  versioned = false;
  noDelete = false;
  async assertUnversioned() {
    if (this.versioned) throw Error("versioned");
  }
  async get(k) {
    return this.objects.get(k) ?? null;
  }
  async put(k, bytes, { absent, etag }) {
    const old = this.objects.get(k);
    if (absent ? !!old : old?.etag !== etag) {
      const error = Error("PreconditionFailed");
      error.name = "PreconditionFailed";
      throw error;
    }
    this.objects.set(k, {
      bytes: Buffer.from(bytes),
      etag: `"${++this.revision}"`,
    });
  }
  async *list(prefix) {
    for (const key of this.objects.keys()) {
      if (key.startsWith(prefix)) yield { key };
    }
  }
  async remove(k) {
    if (!this.noDelete) this.objects.delete(k);
  }
  close() {}
}
const options = (store, clock = () => now) => ({
  store,
  key,
  recoveryId,
  snapshot: snapshot(),
  clock,
});

test("compressed authenticated archives retain old v1 readability and reject tamper/wrong keys", () => {
  const data = snapshot(now, { sentinel: "synthetic-private ".repeat(10000) });
  const bytes = seal(data, key);
  assert.ok(bytes.length < 1500);
  assert.deepEqual(open(bytes, key), data);
  assert.throws(() => open(bytes, "8b".repeat(32)));
  bytes[bytes.length - 1] ^= 1;
  assert.throws(() => open(bytes, key));
  const magic = Buffer.from("HISAAB-SERVICE-v1\n"), nonce = randomBytes(12);
  const cipher = createCipheriv("aes-256-gcm", Buffer.from(key, "hex"), nonce);
  cipher.setAAD(magic);
  const encrypted = Buffer.concat([
    cipher.update(JSON.stringify(data)),
    cipher.final(),
  ]);
  assert.deepEqual(
    open(Buffer.concat([magic, nonce, cipher.getAuthTag(), encrypted]), key),
    data,
  );
  assert.throws(() => open(Buffer.from("HISAAB-SERVICE-v2\n"), key));
});

test("checkpoint health uses captured data time, with warning before the one-hour bound", async () => {
  const store = new MemoryStore();
  const result = await publishArchive(options(store));
  assert.equal(result.status, "healthy");
  const full = await inspectArchive({
    store,
    key,
    recoveryId,
    now,
    full: true,
  });
  assert.deepEqual(full.snapshot, snapshot());
  for (
    const [minutes, status] of [[44, "healthy"], [45, "warning"], [
      60,
      "warning",
    ], [61, "overdue"]]
  ) {
    assert.equal(
      (await inspectArchive({
        store,
        key,
        recoveryId,
        now: now + minutes * 60000,
      })).status,
      status,
    );
  }
  await assert.rejects(
    inspectArchive({ store, key, recoveryId: "other-project", now }),
  );
});

test("failed upload/readback and old/slow capture cannot advance latest", async () => {
  for (const mode of ["upload", "missing", "corrupt", "late"]) {
    const store = new MemoryStore();
    await publishArchive({
      ...options(store),
      snapshot: snapshot(now - 60000),
    });
    const old = store.objects.get(archiveLocation(recoveryId).head);
    const put = store.put.bind(store), get = store.get.bind(store);
    store.put = async (k, bytes, condition) => {
      if (k.includes("snapshots/") && mode === "upload") throw Error("offline");
      return put(k, bytes, condition);
    };
    store.get = async (k) => {
      if (k.includes(`/${now}-`) && mode === "missing") return null;
      const value = await get(k);
      if (k.includes(`/${now}-`) && mode === "corrupt") {
        return { ...value, bytes: Buffer.from("bad") };
      }
      return value;
    };
    let calls = 0;
    await assert.rejects(
      publishArchive(
        options(
          store,
          () => mode === "late" && calls++ > 0 ? now + 46 * 60000 : now,
        ),
      ),
    );
    assert.deepEqual(store.objects.get(archiveLocation(recoveryId).head), old);
  }
  await assert.rejects(
    publishArchive({
      ...options(new MemoryStore()),
      snapshot: snapshot(now - 45 * 60000),
    }),
  );
  assert.throws(() => checkpointAge(snapshot(now + 120000), now));
});

test("concurrent checkpoint publication cannot overwrite a newer authenticated marker", async () => {
  const store = new MemoryStore();
  await publishArchive({ ...options(store), snapshot: snapshot(now - 120000) });
  const oldGet = store.get.bind(store);
  let barrier, release;
  barrier = new Promise((resolve) => {
    release = resolve;
  });
  store.get = async (k) => {
    const result = await oldGet(k);
    if (k.includes(`/${now - 60000}-`)) {
      release();
      await new Promise((r) => setTimeout(r, 20));
    }
    return result;
  };
  const older = publishArchive({
    ...options(store),
    snapshot: snapshot(now - 60000),
  });
  await barrier;
  await publishArchive(options(store));
  await assert.rejects(older);
  assert.equal(
    (await inspectArchive({ store, key, recoveryId, now })).checkpoint,
    new Date(now).toISOString(),
  );
});

test("retention is based on original checkpoint and deletion is readback-verified", async () => {
  const store = new MemoryStore();
  const expired = `${archiveLocation(recoveryId).snapshots}${
    now - recoveryPolicy.retentionMs
  }-00000000-0000-4000-8000-000000000001.hisaab-service`;
  store.objects.set(expired, { bytes: Buffer.from("old"), etag: '"old"' });
  store.objects.set("unrelated/file", {
    bytes: Buffer.from("keep"),
    etag: '"keep"',
  });
  store.noDelete = true;
  await assert.rejects(publishArchive(options(store)));
  assert.equal(await store.get(archiveLocation(recoveryId).head), null);
  store.noDelete = false;
  const result = await publishArchive(options(store));
  assert.equal(result.expiredRemoved, 1);
  assert.ok(store.objects.has("unrelated/file"));
  assert.ok(!store.objects.has(expired));
  store.versioned = true;
  await assert.rejects(
    publishArchive({ ...options(store), snapshot: snapshot(now + 1) }),
  );
});

test("health authenticates markers and full verify also detects missing/corrupt archive", async () => {
  const store = new MemoryStore();
  await assert.rejects(inspectArchive({ store, key, recoveryId, now }));
  const result = await publishArchive(options(store));
  const object = store.objects.get(result.objectKey);
  store.objects.delete(result.objectKey);
  await assert.rejects(
    inspectArchive({ store, key, recoveryId, now, full: true }),
  );
  store.objects.set(result.objectKey, {
    ...object,
    bytes: Buffer.from("changed"),
  });
  await assert.rejects(
    inspectArchive({ store, key, recoveryId, now, full: true }),
  );
  const head = store.objects.get(archiveLocation(recoveryId).head);
  const value = open(head.bytes, key);
  store.objects.set(archiveLocation(recoveryId).head, {
    ...head,
    bytes: seal({ ...value, recoveryId: "wrong-project" }, key),
  });
  await assert.rejects(inspectArchive({ store, key, recoveryId, now }));
});

test("independent restore generations never repeat when restoring an old checkpoint twice", async () => {
  const store = new MemoryStore();
  const input = {
    store,
    key,
    recoveryId,
    snapshot: snapshot(Date.now(), { spaces: [{ restore_epoch: 4 }] }),
  };
  assert.equal(await allocateRestoreEpoch(input), 5);
  assert.equal(await allocateRestoreEpoch(input), 6);
  const parallel = await Promise.all(
    Array.from({ length: 4 }, () => allocateRestoreEpoch(input)),
  );
  assert.deepEqual([...parallel].sort((a, b) => a - b), [7, 8, 9, 10]);
  assert.equal(
    await allocateRestoreEpoch({
      ...input,
      snapshot: snapshot(Date.now(), { spaces: [{ restore_epoch: 20 }] }),
    }),
    21,
  );
  const registry = `${
    archiveLocation(recoveryId).prefix
  }restore-generation.hisaab-service`;
  const previous = await store.get(registry);
  await store.put(
    registry,
    seal({
      format: "hisaab-restore-generation",
      version: 1,
      recoveryId: "wrong-project",
      epoch: 22,
    }, key),
    { etag: previous.etag },
  );
  await assert.rejects(allocateRestoreEpoch(input));
});

test("worker retries failures with bounded backoff, resets after success and never logs secret errors", async () => {
  const controller = new AbortController(), waits = [], logs = [];
  let runs = 0;
  await serve({
    signal: controller.signal,
    run: async () => {
      runs++;
      if (runs < 4) throw Error("secret database URL");
      return { status: "healthy" };
    },
    sleep: async (ms) => {
      waits.push(ms);
      if (waits.length === 4) controller.abort();
    },
    report: (value) => logs.push(value),
  });
  assert.deepEqual(waits, [30000, 60000, 120000, recoveryPolicy.intervalMs]);
  assert.ok(!JSON.stringify(logs).includes("secret"));
  assert.equal(logs.at(-1).event, "verified-checkpoint");
});
