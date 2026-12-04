import { B2ArchiveVersions } from "./b2_archive_versions.mjs";
import { D1ControlStore } from "../functions/_shared/d1_control_store.mjs";
import { archiveLocation, objectTime, hash, fail, recoveryPolicy } from "./recovery_format.mjs";
import { open, seal } from "./service_backup.mjs";

// Explicit version-aware transport. It intentionally has no assertUnversioned.
// B2 exact file versions hold ciphertext; D1 holds encrypted immutable references
// and the atomic head/generation. A D1 outage never falls back to name-level B2.
export class B2D1ArchiveStore {
  #b2; #control; #key; #location; #recoveryId; #clock;
  constructor({ b2, control, key, recoveryId, clock = Date.now }) {
    if (!(b2 instanceof B2ArchiveVersions) || !(control instanceof D1ControlStore) ||
      !/^[a-f0-9]{64}$/i.test(key ?? "")) fail();
    this.#b2 = b2; this.#control = control; this.#key = key;
    this.#recoveryId = recoveryId; this.#location = archiveLocation(recoveryId);
    this.#clock = clock;
  }
  async assertSafeStorage() {
    const b2 = await this.#b2.inspect(), control = await this.#control.inspect();
    if (b2.prefix !== this.#location.prefix || control.recoveryId !== this.#recoveryId) fail();
  }
  #financial(key) {
    if ([this.#location.head, this.#location.prefix + "restore-generation.hisaab-service"].includes(key)) return false;
    const prefix = [this.#location.owners, this.#location.snapshots]
      .find(prefix => typeof key === "string" && key.startsWith(prefix));
    if (!prefix) fail();
    objectTime(key, prefix);
    return true;
  }
  #referenceKey(key) {
    const prefix = key.startsWith(this.#location.snapshots) ? this.#location.snapshots : this.#location.owners;
    return this.#location.prefix + "archive-refs/" + objectTime(key, prefix) + "-" +
      hash(Buffer.from(key)) + ".hisaab-service";
  }
  async #reference(key) {
    const stored = await this.#control.get(this.#referenceKey(key));
    if (!stored) return null;
    const decoded = open(Buffer.from(stored.bytes), this.#key);
    if (decoded?.format !== "hisaab-b2-reference" || decoded.version !== 1 ||
      decoded.recoveryId !== this.#recoveryId || decoded.objectKey !== key ||
      decoded.ref?.fileName !== key) fail();
    return { ref: decoded.ref, etag: stored.etag };
  }
  async get(key) {
    if (!this.#financial(key)) {
      const stored = await this.#control.get(key);
      return stored ? { bytes: Buffer.from(stored.bytes), etag: stored.etag } : null;
    }
    const stored = await this.#reference(key);
    if (!stored) return null;
    return { bytes: await this.#b2.read(stored.ref), etag: stored.etag };
  }
  async head(key) {
    if (!this.#financial(key)) return this.#control.head(key);
    const stored = await this.#reference(key);
    if (!stored) {
      // Cleanup verification includes unreferenced/orphan versions, including
      // hidden files. A missing D1 reference alone is not financial erasure.
      for await (const item of this.#b2.versions(key)) {
        if (item.fileName === key) return { etag: item.fileId, bytes: null };
      }
      return null;
    }
    return { ...await this.#b2.head(stored.ref), etag: stored.etag };
  }
  async put(key, input, options = {}) {
    if (!this.#financial(key)) return this.#control.put(key, input, options);
    if (options.absent !== true || options.etag !== undefined) fail();
    if (await this.#reference(key)) {
      throw Object.assign(Error("Archive reference conflict."), { name: "PreconditionFailed" });
    }
    const ref = await this.#b2.upload(key, Buffer.from(input));
    const bytes = seal({ format: "hisaab-b2-reference", version: 1,
      recoveryId: this.#recoveryId, objectKey: key, ref }, this.#key);
    // A lost/CAS-losing publication leaves only an unreferenced immutable B2
    // version; retention inventory still finds it. Never overwrite a winner.
    await this.#control.put(this.#referenceKey(key), bytes, { absent: true });
    const verified = await this.#reference(key);
    if (!verified || JSON.stringify(verified.ref) !== JSON.stringify(ref)) fail();
  }
  async *list(prefix) {
    if (![this.#location.snapshots, this.#location.owners].includes(prefix)) fail();
    const names = new Set();
    // Complete inventory before a caller deletes: deletion cannot shift the
    // provider's continuation cursor. Includes orphan/hide/unfinished versions.
    for await (const item of this.#b2.versions(prefix)) names.add(item.fileName);
    // Provider lifecycle can erase bytes during a prolonged worker outage.
    // Time-indexed opaque references find that remaining metadata without
    // downloading every active reference or treating name absence as erasure.
    const referencePrefix = this.#location.prefix + "archive-refs/";
    for await (const item of this.#control.list(referencePrefix)) {
      const match = /^(\d{13})-/.exec(item.key.slice(referencePrefix.length));
      if (!match || this.#clock() - Number(match[1]) <= recoveryPolicy.retentionMs) continue;
      const stored = await this.#control.get(item.key);
      if (!stored) continue; // Concurrent verified cleanup.
      const decoded = open(Buffer.from(stored.bytes), this.#key);
      if (decoded?.format !== "hisaab-b2-reference" || decoded.version !== 1 ||
        decoded.recoveryId !== this.#recoveryId || !this.#financial(decoded.objectKey) ||
        this.#referenceKey(decoded.objectKey) !== item.key || decoded.ref?.fileName !== decoded.objectKey) fail();
      if (decoded.objectKey.startsWith(prefix)) names.add(decoded.objectKey);
    }
    for (const key of [...names].sort()) yield { key };
  }
  async remove(key) {
    if (!this.#financial(key)) fail();
    const prefix = key.startsWith(this.#location.snapshots) ? this.#location.snapshots : this.#location.owners;
    if (this.#clock() - objectTime(key, prefix) <= recoveryPolicy.retentionMs) fail();
    const reference = await this.#reference(key);
    const deleted = await this.#b2.deleteExpired(key);
    if (deleted.verifiedAbsent !== true) fail();
    if (reference) {
      try {
        await this.#control.remove(this.#referenceKey(key), { etag: reference.etag });
      } catch (error) {
        if (error.name !== "PreconditionFailed" ||
          await this.#control.get(this.#referenceKey(key))) throw error;
      }
    }
    if (await this.head(key)) fail();
  }
  readHealth() { return this.#control.readHealth(); }
  publishHealth(value) { return this.#control.publishHealth(value); }
  close() { this.#b2.close(); this.#control.close(); }
}

// Existing S3 and test transports retain their original unversioned check.
// Only this concrete reviewed transport selects explicit version-aware policy.
export async function assertArchiveStorage(store) {
  if (store instanceof B2D1ArchiveStore) await store.assertSafeStorage();
  else await store.assertUnversioned();
}
