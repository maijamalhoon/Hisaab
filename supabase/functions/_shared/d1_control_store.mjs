const uuid = /^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$/;
const invalid = () => {
  throw Error("Independent control validation failed.");
};
const roles = ["edge", "archive", "monitor", "operator"];
const to64 = (bytes) => btoa(String.fromCharCode(...bytes));
function from64(value) {
  if (typeof value !== "string" || value.length < 4 || value.length > 21848) {
    invalid();
  }
  let bytes;
  try {
    bytes = Uint8Array.from(atob(value), (c) => c.charCodeAt(0));
  } catch {
    invalid();
  }
  if (!bytes.length || bytes.length > 16384 || to64(bytes) !== value) invalid();
  return bytes;
}

// Shared by Node operations and Deno Edge. Tokens stay in protected server
// configuration. This transports opaque authenticated ciphertext, never ledger
// records or encryption keys. There is no S3/absence-cache fallback on failure.
export class D1ControlStore {
  #endpoint;
  #role;
  #token;
  #recoveryId;
  #registryId;
  #prefix;
  #fetch;
  #signal;
  #stop = new AbortController();

  constructor(
    {
      endpoint,
      role,
      token,
      recoveryId,
      registryId,
      signal = undefined,
      fetch: request = globalThis.fetch,
    },
  ) {
    let url;
    try {
      url = new URL(endpoint);
    } catch {
      invalid();
    }
    if (
      url.protocol !== "https:" || url.username || url.password || url.port ||
      url.pathname !== "/" || url.search || url.hash ||
      !/^[a-z0-9-]+\.[a-z0-9-]+\.workers\.dev$/.test(url.hostname) ||
      !roles.includes(role) || !/^[a-f0-9]{64}$/.test(token ?? "") ||
      !/^[a-z0-9][a-z0-9-]{2,62}$/.test(recoveryId ?? "") ||
      !uuid.test(registryId ?? "")
    ) invalid();
    this.#endpoint = url;
    this.#role = role;
    this.#token = token;
    this.#recoveryId = recoveryId;
    this.#registryId = registryId;
    this.#prefix = `hisaab/${recoveryId}/`;
    this.#fetch = request;
    this.#signal = AbortSignal.any([
      signal ?? new AbortController().signal,
      this.#stop.signal,
    ]);
  }

  #key(key) {
    if (typeof key !== "string" || !key.startsWith(this.#prefix)) invalid();
    if (
      !/^(latest|restore-generation|revocation-journal)\.hisaab-service$|^revocations\/[a-f0-9]{64}\.hisaab-service$|^archive-refs\/(?:\d{13}-)?[a-f0-9]{64}\.hisaab-service$/
        .test(key.slice(this.#prefix.length))
    ) invalid();
  }

  async #call(operation, body) {
    this.#signal.throwIfAborted();
    let response, result;
    try {
      response = await this.#fetch(
        new URL(`/v1/${operation}`, this.#endpoint),
        {
          method: "POST",
          redirect: "error",
          headers: {
            authorization: `Hisaab ${this.#role}:${this.#token}`,
            "content-type": "application/json",
            "cache-control": "no-store",
            "x-hisaab-recovery-id": this.#recoveryId,
            "x-hisaab-registry-id": this.#registryId,
          },
          body: JSON.stringify(body),
          signal: AbortSignal.any([this.#signal, AbortSignal.timeout(8000)]),
        },
      );
      const length = response.headers.get("content-length");
      if (
        length !== null && (!/^\d+$/.test(length) || Number(length) > 65536)
      ) {
        await response.body?.cancel();
        invalid();
      }
      const chunks = [];
      let size = 0;
      for await (const chunk of response.body ?? []) {
        size += chunk.length;
        if (size > 65536) invalid();
        chunks.push(chunk);
      }
      if (length !== null && Number(length) !== size) invalid();
      const bytes = new Uint8Array(size);
      let offset = 0;
      for (const chunk of chunks) {
        bytes.set(chunk, offset);
        offset += chunk.length;
      }
      result = JSON.parse(
        new TextDecoder("utf-8", { fatal: true }).decode(bytes),
      );
      if (
        !result || typeof result !== "object" || Array.isArray(result) ||
        response.headers.get("cache-control") !== "no-store"
      ) invalid();
    } catch {
      throw Error("Independent control request failed.");
    }
    if (
      response.status === 404 && operation === "read" &&
      result.absent === true &&
      Object.keys(result).length === 1
    ) return null;
    if (
      response.status === 412 && result.conflict === true &&
      Object.keys(result).length === 1
    ) {
      throw Object.assign(Error("Independent control conflict."), {
        name: "PreconditionFailed",
      });
    }
    if (response.status !== 200) {
      throw Error("Independent control request failed.");
    }
    return result;
  }

  #record(result, key) {
    if (result?.key !== key || !uuid.test(result.etag ?? "")) invalid();
    return { bytes: from64(result.value), etag: result.etag };
  }

  async inspect() {
    const result = await this.#call("inspect", {});
    if (
      result.format !== "hisaab-control-v1" ||
      result.recoveryId !== this.#recoveryId ||
      result.registryId !== this.#registryId || result.role !== this.#role ||
      result.primaryReads !== true || result.immutableRevocations !== true
    ) invalid();
    return {
      recoveryId: this.#recoveryId,
      registryId: this.#registryId,
      role: this.#role,
    };
  }

  async assertSafeStorage() {
    await this.inspect();
  }

  async readHealth() {
    const result = await this.#call("health-read", {});
    if (!result || (result.value !== null && typeof result.value !== "string")) invalid();
    return result.value;
  }

  async publishHealth(value) {
    if (typeof value !== "string" || value.length > 4096) invalid();
    const result = await this.#call("health-publish", { value });
    if (result?.published !== true) invalid();
  }

  async recoveryHealth() {
    const result = await this.#call("health", {});
    if (result?.format !== "hisaab-monitor-v1" || typeof result.ready !== "boolean" ||
        typeof result.monitorFresh !== "boolean" || typeof result.alertsReady !== "boolean" ||
        !["healthy", "warning", "overdue", "verification_required", "head_changed", "unavailable"].includes(result.status)) invalid();
    return result;
  }

  async get(key) {
    this.#key(key);
    const result = await this.#call("read", { key });
    return result === null ? null : this.#record(result, key);
  }

  async head(key) {
    const result = await this.get(key);
    return result ? { etag: result.etag, bytes: result.bytes.length } : null;
  }

  async put(key, input, { absent = false, etag } = {}) {
    this.#key(key);
    if (
      !(input instanceof Uint8Array) || !input.length || input.length > 16384 ||
      (absent ? etag !== undefined : !uuid.test(etag ?? ""))
    ) invalid();
    const value = to64(Uint8Array.from(input));
    const result = this.#record(
      await this.#call(absent ? "create" : "cas", {
        key,
        value,
        ...(absent ? {} : { etag }),
      }),
      key,
    );
    if (to64(result.bytes) !== value) invalid();
  }

  async *list(prefix) {
    if (
      ![`${this.#prefix}revocations/`, `${this.#prefix}archive-refs/`].includes(
        prefix,
      )
    ) invalid();
    let after = null;
    const seen = new Set();
    do {
      const result = await this.#call("list", { prefix, after });
      if (
        !Array.isArray(result.keys) || result.keys.length > 100 ||
        (result.after !== null &&
          (result.keys.length !== 100 || result.after !== result.keys.at(-1)))
      ) invalid();
      for (const key of result.keys) {
        this.#key(key);
        if (
          !key.startsWith(prefix) || (after !== null && key <= after) ||
          seen.has(key) || seen.size >= 100000
        ) invalid();
        seen.add(key);
        after = key;
        yield { key };
      }
      after = result.after;
    } while (after !== null);
  }

  async remove(key, { etag } = {}) {
    this.#key(key);
    if (
      !key.startsWith(`${this.#prefix}archive-refs/`) || !uuid.test(etag ?? "")
    ) invalid();
    const result = await this.#call("remove", { key, etag });
    if (result.removed !== true || Object.keys(result).length !== 1) invalid();
  }

  close() {
    this.#stop.abort();
  }
}
