const encoder = new TextEncoder(), decoder = new TextDecoder();
const day = 86400000;
const uuid = /^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$/;
const from64 = (text) => Uint8Array.from(atob(text), (c) => c.charCodeAt(0));
const to64 = (bytes) => btoa(String.fromCharCode(...bytes));
const invalid = () => {
  throw Error("Revocation journal validation failed.");
};

// Shared by Node operations and the Deno Edge gate. Objects are immutable and
// never negative-cached; a database rollback cannot roll this journal back.
export class RevocationJournal {
  constructor({ store, key, recoveryId, clock = Date.now }) {
    if (
      !/^[a-f0-9]{64}$/i.test(key ?? "") ||
      !/^[a-z0-9][a-z0-9-]{2,62}$/.test(recoveryId ?? "")
    ) invalid();
    this.store = store;
    this.recoveryId = recoveryId;
    this.clock = clock;
    this.bytes = Uint8Array.from(key.match(/../g), (b) => parseInt(b, 16));
    this.prefix = `hisaab/${recoveryId}/revocations/`;
    this.marker = `hisaab/${recoveryId}/revocation-journal.hisaab-service`;
  }
  async assertReady() {
    const object = await this.store.get(this.marker);
    if (!object) invalid();
    const record = await this.decodeEnvelope(object.bytes);
    if (
      record?.format !== "hisaab-revocation-journal" || record.version !== 1 ||
      record.recoveryId !== this.recoveryId
    ) invalid();
  }
  // Explicit operator provisioning only. Requests never create a missing
  // registry: a wrong bucket or key must not look like zero deleted accounts.
  async initialize() {
    await this.store.assertUnversioned();
    if (await this.store.get(this.marker)) return this.assertReady();
    for await (const _ of this.store.list(this.prefix)) invalid();
    try {
      await this.store.put(
        this.marker,
        await this.encode({
          format: "hisaab-revocation-journal",
          version: 1,
          recoveryId: this.recoveryId,
        }),
        { absent: true },
      );
    } catch (e) {
      if (
        e.name !== "PreconditionFailed" && e.$metadata?.httpStatusCode !== 412
      ) throw e;
    }
    await this.assertReady();
  }
  async objectKey(owner) {
    if (!uuid.test(owner ?? "")) invalid();
    const key = await crypto.subtle.importKey(
      "raw",
      this.bytes,
      { name: "HMAC", hash: "SHA-256" },
      false,
      ["sign"],
    );
    const signature = new Uint8Array(
      await crypto.subtle.sign(
        "HMAC",
        key,
        encoder.encode(`revocation:${this.recoveryId}:${owner}`),
      ),
    );
    return `${this.prefix}${
      Array.from(signature, (b) => b.toString(16).padStart(2, "0")).join("")
    }.hisaab-service`;
  }
  validate(record, owner) {
    if (
      record?.format !== "hisaab-revocation" || record.version !== 1 ||
      record.recoveryId !== this.recoveryId ||
      !uuid.test(record.owner_id ?? "") ||
      (owner && record.owner_id !== owner) ||
      !Number.isFinite(Date.parse(record.revoked_at)) ||
      Date.parse(record.revoked_at) > this.clock() + 60000 ||
      Date.parse(record.purge_due_at) !==
        Date.parse(record.revoked_at) + 30 * day
    ) invalid();
    return record;
  }
  async encode(record) {
    const nonce = crypto.getRandomValues(new Uint8Array(12));
    const key = await crypto.subtle.importKey(
      "raw",
      this.bytes,
      "AES-GCM",
      false,
      ["encrypt"],
    );
    const encrypted = await crypto.subtle.encrypt(
      {
        name: "AES-GCM",
        iv: nonce,
        additionalData: encoder.encode(
          `hisaab-revocation-v1:${this.recoveryId}`,
        ),
      },
      key,
      encoder.encode(JSON.stringify(record)),
    );
    return encoder.encode(
      JSON.stringify({
        version: 1,
        nonce: to64(nonce),
        ciphertext: to64(new Uint8Array(encrypted)),
      }),
    );
  }
  async decodeEnvelope(bytes) {
    if (bytes.length > 4096) invalid();
    const envelope = JSON.parse(decoder.decode(bytes));
    if (
      envelope.version !== 1 || typeof envelope.nonce !== "string" ||
      typeof envelope.ciphertext !== "string"
    ) invalid();
    const nonce = from64(envelope.nonce);
    if (nonce.length !== 12) invalid();
    const key = await crypto.subtle.importKey(
      "raw",
      this.bytes,
      "AES-GCM",
      false,
      ["decrypt"],
    );
    const plain = await crypto.subtle.decrypt(
      {
        name: "AES-GCM",
        iv: nonce,
        additionalData: encoder.encode(
          `hisaab-revocation-v1:${this.recoveryId}`,
        ),
      },
      key,
      from64(envelope.ciphertext),
    );
    return JSON.parse(decoder.decode(plain));
  }
  async decode(bytes, owner) {
    return this.validate(await this.decodeEnvelope(bytes), owner);
  }
  async get(owner) {
    await this.assertReady();
    const object = await this.store.get(await this.objectKey(owner));
    return object ? this.decode(object.bytes, owner) : null;
  }
  async revoke(owner) {
    await this.store.assertUnversioned();
    const existing = await this.get(owner);
    if (existing) return existing;
    const record = {
      format: "hisaab-revocation",
      version: 1,
      recoveryId: this.recoveryId,
      owner_id: owner,
      revoked_at: new Date(this.clock()).toISOString(),
      purge_due_at: new Date(this.clock() + 30 * day).toISOString(),
      purged_at: null,
    };
    // Use a single captured clock for the exact deadline, including slow crypto.
    record.purge_due_at = new Date(Date.parse(record.revoked_at) + 30 * day)
      .toISOString();
    try {
      await this.store.put(
        await this.objectKey(owner),
        await this.encode(record),
        { absent: true },
      );
    } catch (e) {
      if (
        e.name !== "PreconditionFailed" && e.$metadata?.httpStatusCode !== 412
      ) throw e;
    }
    const verified = await this.get(owner);
    if (!verified) invalid();
    return verified;
  }
  async export() {
    await this.store.assertUnversioned();
    await this.assertReady();
    const createdAt = new Date(this.clock()).toISOString(), revocations = [];
    for await (const object of this.store.list(this.prefix)) {
      if (!object.key.startsWith(this.prefix)) invalid();
      const remote = await this.store.get(object.key);
      if (!remote) invalid();
      const record = await this.decode(remote.bytes);
      if (await this.objectKey(record.owner_id) !== object.key) invalid();
      revocations.push({
        owner_id: record.owner_id,
        revoked_at: record.revoked_at,
        purge_due_at: record.purge_due_at,
        purged_at: null,
      });
    }
    return {
      format: "hisaab-service-snapshot",
      version: 1,
      createdAt,
      spaces: [],
      receipts: [],
      revocations,
    };
  }
}
