import test from "node:test";
import assert from "node:assert/strict";
import { RevocationJournal } from "../../functions/_shared/revocation_journal.mjs";

const key = "9a".repeat(32), recoveryId = "test-service", now = Date.now();
const owner = "11111111-1111-4111-8111-111111111111",
  other = "22222222-2222-4222-8222-222222222222";
class Store {
  objects = new Map();
  failWrite = false;
  failRead = false;
  missingReadback = false;
  versioned = false;
  async assertUnversioned() {
    if (this.versioned) throw Error("versioned");
  }
  async get(k) {
    if (this.failRead) throw Error("offline");
    return this.objects.get(k) ?? null;
  }
  async put(k, bytes) {
    if (this.failWrite) throw Error("offline");
    if (this.objects.has(k)) {
      throw Object.assign(Error("precondition"), {
        name: "PreconditionFailed",
      });
    }
    if (!this.missingReadback) this.objects.set(k, { bytes });
  }
  async *list(prefix) {
    for (const k of this.objects.keys()) {
      if (k.startsWith(prefix)) yield { key: k };
    }
  }
}
const journal = (store, extra = {}) =>
  new RevocationJournal({ store, key, recoveryId, clock: () => now, ...extra });

test("revocation is encrypted, opaque, permanent and idempotent with its original deadline", async () => {
  const store = new Store(), first = journal(store);
  await first.initialize();
  assert.equal(await first.get(owner), null);
  const record = await first.revoke(owner);
  const later = journal(store, { clock: () => now + 86400000 });
  assert.deepEqual(await later.revoke(owner), record);
  const objectKey = await first.objectKey(owner),
    bytes = store.objects.get(objectKey).bytes;
  assert.ok(!objectKey.includes(owner));
  assert.ok(!new TextDecoder().decode(bytes).includes(owner));
  assert.equal(
    Date.parse(record.purge_due_at) - Date.parse(record.revoked_at),
    30 * 86400000,
  );
  const exported = await later.export();
  assert.equal(exported.revocations.length, 1);
  assert.equal(exported.revocations[0].owner_id, owner);
  assert.equal(exported.spaces.length, 0);
});

test("journal denies wrong key, cross-project/owner substitution, corrupt and missing readbacks", async () => {
  const store = new Store(), registry = journal(store);
  await registry.initialize();
  await registry.revoke(owner);
  const bytes = store.objects.get(await registry.objectKey(owner)).bytes;
  await assert.rejects(
    journal(store, { key: "8b".repeat(32) }).decode(bytes, owner),
  );
  await assert.rejects(
    journal(store, { recoveryId: "other-service" }).decode(bytes, owner),
  );
  store.objects.set(await registry.objectKey(other), { bytes });
  await assert.rejects(registry.get(other));
  const corrupt = Uint8Array.from(bytes);
  corrupt[corrupt.length - 4] ^= 1;
  await assert.rejects(registry.decode(corrupt, owner));
  const broken = new Store();
  broken.missingReadback = true;
  await assert.rejects(journal(broken).revoke(owner));
});

test("storage outages fail closed and absent records are never cached across requests", async () => {
  const store = new Store(), registry = journal(store);
  await registry.initialize();
  assert.equal(await registry.get(owner), null);
  store.failWrite = true;
  await assert.rejects(registry.revoke(owner));
  assert.equal(await registry.get(owner), null);
  store.failWrite = false;
  await registry.revoke(owner);
  assert.ok(await registry.get(owner));
  store.failRead = true;
  await assert.rejects(registry.get(owner));
  store.failRead = false;
  store.versioned = true;
  await assert.rejects(registry.revoke(other));
});

test("concurrent deletion requests preserve one authenticated revocation and reject invalid owners", async () => {
  const store = new Store(), registry = journal(store);
  await registry.initialize();
  const results = await Promise.all(
    Array.from({ length: 5 }, () => registry.revoke(owner)),
  );
  assert.ok(
    results.every((r) => JSON.stringify(r) === JSON.stringify(results[0])),
  );
  assert.equal(store.objects.size, 2);
  await assert.rejects(registry.revoke("../another-owner"));
  store.objects.set(`${registry.prefix}unexpected`, {
    bytes: store.objects.values().next().value.bytes,
  });
  await assert.rejects(registry.export());
});

test("missing registry, wrong key and rolled-back configuration never mean an empty journal", async () => {
  const store = new Store(), registry = journal(store);
  await assert.rejects(registry.get(owner));
  await assert.rejects(registry.export());
  await registry.initialize();
  await registry.revoke(owner);
  await assert.rejects(journal(store, { key: "8b".repeat(32) }).get(owner));
  await assert.rejects(journal(store, { key: "8b".repeat(32) }).initialize());
  await assert.rejects(
    journal(store, { recoveryId: "other-service" }).export(),
  );
  store.objects.delete(registry.marker);
  await assert.rejects(registry.get(owner));
  await assert.rejects(registry.initialize());
  const broken = new Store();
  broken.missingReadback = true;
  await assert.rejects(journal(broken).initialize());
});
