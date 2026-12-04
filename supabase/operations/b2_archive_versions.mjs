import { createHash, randomBytes, randomUUID } from "node:crypto";
import {
  archiveLocation,
  objectTime,
  recoveryPolicy,
} from "./recovery_format.mjs";
import { maxArchiveBytes, open, seal } from "./service_backup.mjs";

const invalid = () => {
  throw Error("B2 archive validation failed.");
};
const token = (value) =>
  typeof value === "string" &&
  /^[A-Za-z0-9_-]{1,250}$/.test(value);
const digest = (bytes, algorithm) =>
  createHash(algorithm).update(bytes).digest("hex");
const readCapabilities = [
  "listBuckets",
  "listFiles",
  "readFiles",
  "readBucketRetentions",
  "readBucketReplications",
  "readBucketLifecycleRules",
];
const permittedCapabilities = new Set([
  ...readCapabilities,
  "writeFiles",
  "deleteFiles",
  "readBucketEncryption",
  "readFileRetentions",
  "readFileLegalHolds",
]);

// Provider-issued URLs carry credentials. Never follow redirects or send a B2
// token to an arbitrary host supplied in a malformed authorization response.
function providerUrl(value, upload = false, bucketId) {
  if (typeof value !== "string" || /\/(?:\.|%2e){1,2}(?:\/|[?#]|$)/i.test(value)) invalid();
  let url;
  try {
    url = new URL(value);
  } catch {
    invalid();
  }
  if (
    url.protocol !== "https:" || url.username || url.password || url.port ||
    url.hash || !(url.hostname.endsWith(".backblazeb2.com") ||
      (upload && /^pod-[0-9-]+\.backblaze\.com$/.test(url.hostname))) ||
    (!upload && (url.pathname !== "/" || url.search)) ||
    (upload && !/^\/b2api\/v4\/b2_upload_file(?:\/[A-Za-z0-9_-]{1,250}\/[A-Za-z0-9_-]{1,250})?$/.test(url.pathname)) ||
    (upload && url.pathname.startsWith("/b2api/v4/b2_upload_file/") &&
      url.pathname.split("/")[4] !== bucketId)
  ) invalid();
  return url;
}

async function boundedBytes(response, maximum) {
  const length = response.headers.get("content-length");
  if (length !== null && (!/^\d+$/.test(length) || Number(length) > maximum)) {
    await response.body?.cancel();
    invalid();
  }
  const chunks = [];
  let size = 0;
  try {
    for await (const chunk of response.body ?? []) {
      size += chunk.length;
      if (size > maximum) invalid();
      chunks.push(Buffer.from(chunk));
    }
  } catch {
    throw Error("B2 response could not be verified.");
  }
  if (length !== null && size !== Number(length)) invalid();
  return Buffer.concat(chunks);
}

// Immutable financial-object primitive, deliberately NOT the conditional S3
// store interface. B2 version IDs do not provide CAS for latest/journal/epoch.
// A separate authenticated, atomic control service must publish these refs.
export class B2ArchiveVersions {
  #config;
  #fetch;
  #signal;
  #stop = new AbortController();
  #ready;
  #location;
  #clock;

  constructor({
    accountId,
    bucketId,
    applicationKeyId,
    applicationKey,
    recoveryId,
    mode = "reader",
    signal,
    fetch: request = globalThis.fetch,
    clock = Date.now,
  }) {
    if (
      ![accountId, bucketId, applicationKeyId].every(token) ||
      typeof applicationKey !== "string" || !applicationKey ||
      /[\r\n:]/.test(applicationKey) || !["reader", "writer"].includes(mode)
    ) invalid();
    this.#config = {
      accountId,
      bucketId,
      applicationKeyId,
      applicationKey,
      mode,
    };
    this.#location = archiveLocation(recoveryId);
    this.#fetch = request;
    this.#clock = clock;
    this.#signal = AbortSignal.any([
      signal ?? new AbortController().signal,
      this.#stop.signal,
    ]);
  }

  #key(key) {
    const prefix = [this.#location.snapshots, this.#location.owners]
      .find((value) => typeof key === "string" && key.startsWith(value));
    if (!prefix) invalid();
    return objectTime(key, prefix);
  }

  async #request(url, options = {}) {
    this.#signal.throwIfAborted();
    let response;
    try {
      response = await this.#fetch(url, {
        ...options,
        redirect: "error",
        signal: AbortSignal.any([this.#signal, AbortSignal.timeout(60000)]),
      });
    } catch {
      throw Error("B2 request failed.");
    }
    if (!response.ok) {
      // Never propagate provider messages/URLs/headers that may contain secrets.
      let code;
      try {
        code =
          JSON.parse((await boundedBytes(response, 65536)).toString()).code;
      } catch { /* A malformed error is still a failed operation. */ }
      const error = Error(`B2 request failed (HTTP ${response.status}).`);
      error.status = response.status;
      error.fileNotPresent = [400, 404].includes(response.status) &&
        code === "file_not_present";
      throw error;
    }
    return response;
  }

  async #json(url, options) {
    const response = await this.#request(url, options);
    try {
      return JSON.parse(
        (await boundedBytes(response, 2 * 1024 * 1024)).toString(),
      );
    } catch {
      throw Error("B2 metadata could not be verified.");
    }
  }

  #api(session, method, parameters) {
    return this.#json(new URL(`/b2api/v4/${method}`, session.apiUrl), {
      method: "POST",
      headers: {
        authorization: session.authorizationToken,
        "content-type": "application/json",
      },
      body: JSON.stringify(parameters),
    });
  }

  async #initialize() {
    const config = this.#config;
    const auth = await this.#json(
      "https://api.backblazeb2.com/b2api/v4/b2_authorize_account",
      {
        headers: {
          authorization: "Basic " + Buffer.from(
            `${config.applicationKeyId}:${config.applicationKey}`,
          ).toString("base64"),
        },
      },
    );
    const storage = auth?.apiInfo?.storageApi, allowed = storage?.allowed;
    const capabilities = allowed?.capabilities;
    const required = config.mode === "writer"
      ? [...readCapabilities, "writeFiles", "deleteFiles"]
      : readCapabilities;
    if (
      auth?.accountId !== config.accountId ||
      typeof auth.authorizationToken !== "string" || !auth.authorizationToken ||
      !Array.isArray(allowed?.buckets) || allowed.buckets.length !== 1 ||
      allowed.buckets[0]?.id !== config.bucketId ||
      allowed.namePrefix !== this.#location.prefix ||
      !Array.isArray(capabilities) ||
      required.some((value) => !capabilities.includes(value)) ||
      capabilities.some((value) => !permittedCapabilities.has(value)) ||
      (config.mode === "reader" &&
        capabilities.some((value) =>
          ["writeFiles", "deleteFiles"].includes(value)
        ))
    ) invalid();
    const session = {
      authorizationToken: auth.authorizationToken,
      apiUrl: providerUrl(storage.apiUrl),
      downloadUrl: providerUrl(storage.downloadUrl),
    };
    const result = await this.#api(session, "b2_list_buckets", {
      accountId: config.accountId,
      bucketId: config.bucketId,
    });
    const bucket = result?.buckets?.[0], lock = bucket?.fileLockConfiguration;
    const replication = bucket?.replicationConfiguration;
    const replicationValue =
      replication && Object.hasOwn(replication, "isClientAuthorizedToRead")
        ? (replication.isClientAuthorizedToRead === true
          ? replication.value
          : undefined)
        : replication;
    if (
      !Array.isArray(result?.buckets) || result.buckets.length !== 1 ||
      bucket.accountId !== config.accountId ||
      bucket.bucketId !== config.bucketId ||
      bucket.bucketType !== "allPrivate" ||
      lock?.isClientAuthorizedToRead !== true ||
      lock.value?.isFileLockEnabled !== false ||
      lock.value?.defaultRetention?.mode !== null ||
      lock.value?.defaultRetention?.period !== null ||
      !Object.hasOwn(bucket, "replicationConfiguration") ||
      (replicationValue !== null && (
        replicationValue?.asReplicationSource !== null ||
        replicationValue?.asReplicationDestination !== null
      )) || !Array.isArray(bucket.lifecycleRules) ||
      bucket.lifecycleRules.length > 100
    ) {
      const error = Error("B2 archive validation failed.");
      error.checks = {
        singleBucket: Array.isArray(result?.buckets) &&
          result.buckets.length === 1,
        accountMatches: bucket?.accountId === config.accountId,
        bucketMatches: bucket?.bucketId === config.bucketId,
        private: bucket?.bucketType === "allPrivate",
        lockReadable: lock?.isClientAuthorizedToRead === true,
        lockDisabled: lock?.value?.isFileLockEnabled === false,
        defaultModeNull: lock?.value?.defaultRetention?.mode === null,
        defaultPeriodNull: lock?.value?.defaultRetention?.period === null,
        defaultPeriodMissing: !!lock?.value?.defaultRetention &&
          !Object.hasOwn(lock.value.defaultRetention, "period"),
        replicationPresent: !!bucket &&
          Object.hasOwn(bucket, "replicationConfiguration"),
        replicationReadable: replication?.isClientAuthorizedToRead === true,
        replicationValueNull: replication?.value === null,
        replicationRawNull: replication === null,
        noReplicationSource: replicationValue?.asReplicationSource === null,
        noReplicationDestination:
          replicationValue?.asReplicationDestination === null,
        lifecycleArray: Array.isArray(bucket?.lifecycleRules),
        lifecycleBounded: Array.isArray(bucket?.lifecycleRules) &&
          bucket.lifecycleRules.length <= 100,
      };
      throw error;
    }
    // Lifecycle timing is recorded for the hosted retention gate, not treated
    // as proof that the provider erased all physical copies within 30 days.
    return {
      ...session,
      lifecycleRules: structuredClone(bucket.lifecycleRules),
    };
  }

  async inspect() {
    this.#signal.throwIfAborted();
    const session = await (this.#ready ??= this.#initialize());
    return {
      accountId: this.#config.accountId,
      bucketId: this.#config.bucketId,
      prefix: this.#location.prefix,
      lifecycleRules: structuredClone(session.lifecycleRules),
    };
  }

  async #session() {
    await this.inspect();
    return this.#ready;
  }

  #metadata(item, { fileName, fileId, action = "upload" } = {}) {
    this.#key(item?.fileName);
    if (
      item.accountId !== this.#config.accountId ||
      item.bucketId !== this.#config.bucketId || !token(item.fileId) ||
      item.action !== action || (fileName && item.fileName !== fileName) ||
      (fileId && item.fileId !== fileId) ||
      !Number.isSafeInteger(item.uploadTimestamp) ||
      item.uploadTimestamp <= 0 ||
      !Number.isSafeInteger(item.contentLength) || item.contentLength < 0 ||
      item.contentLength > maxArchiveBytes ||
      (action === "upload"
        ? !/^[a-f0-9]{40}$/.test(item.contentSha1 ?? "")
        : item.contentLength !== 0)
    ) invalid();
    return item;
  }

  #reference(ref) {
    this.#key(ref?.fileName);
    if (
      ref.format !== "hisaab-b2-file-v1" ||
      ref.accountId !== this.#config.accountId ||
      ref.bucketId !== this.#config.bucketId ||
      !token(ref.fileId) || !Number.isSafeInteger(ref.size) || ref.size <= 0 ||
      ref.size > maxArchiveBytes || !/^[a-f0-9]{40}$/.test(ref.sha1 ?? "") ||
      !/^[a-f0-9]{64}$/.test(ref.sha256 ?? "")
    ) invalid();
  }

  async upload(fileName, input) {
    const capturedAt = this.#key(fileName), now = this.#clock();
    if (
      this.#config.mode !== "writer" || !Buffer.isBuffer(input) ||
      !input.length || input.length > maxArchiveBytes ||
      capturedAt > now + 60000 || now - capturedAt > recoveryPolicy.maximumAgeMs
    ) invalid();
    // Snapshot caller bytes before await; a caller cannot mutate the hash/body
    // pair while authorization/upload is in flight.
    const bytes = Buffer.from(input), sha1 = digest(bytes, "sha1");
    const session = await this.#session();
    const upload = await this.#api(session, "b2_get_upload_url", {
      bucketId: this.#config.bucketId,
    });
    if (
      upload?.bucketId !== this.#config.bucketId ||
      typeof upload.authorizationToken !== "string" ||
      !upload.authorizationToken
    ) invalid();
    const result = this.#metadata(
      await this.#json(providerUrl(upload.uploadUrl, true, this.#config.bucketId), {
        method: "POST",
        headers: {
          authorization: upload.authorizationToken,
          "content-type": "application/octet-stream",
          "content-length": String(bytes.length),
          "x-bz-file-name": encodeURIComponent(fileName),
          "x-bz-content-sha1": sha1,
          "x-bz-info-b2-cache-control": "no-store",
        },
        body: bytes,
      }),
      { fileName },
    );
    if (result.contentLength !== bytes.length || result.contentSha1 !== sha1) {
      invalid();
    }
    const ref = Object.freeze({
      format: "hisaab-b2-file-v1",
      accountId: this.#config.accountId,
      bucketId: this.#config.bucketId,
      fileName,
      fileId: result.fileId,
      size: bytes.length,
      sha1,
      sha256: digest(bytes, "sha256"),
    });
    await this.read(ref); // Authenticate the exact uploaded version before returning a ref.
    return ref;
  }

  async head(ref) {
    ref = Object.freeze({ ...ref });
    this.#reference(ref);
    const session = await this.#session();
    const info = this.#metadata(
      await this.#api(session, "b2_get_file_info", {
        fileId: ref.fileId,
      }),
      ref,
    );
    if (info.contentLength !== ref.size || info.contentSha1 !== ref.sha1) {
      invalid();
    }
    return { bytes: ref.size };
  }

  async read(ref) {
    ref = Object.freeze({ ...ref });
    await this.head(ref);
    const session = await this.#session();
    const url = new URL(
      "/b2api/v4/b2_download_file_by_id",
      session.downloadUrl,
    );
    url.searchParams.set("fileId", ref.fileId);
    const response = await this.#request(url, {
      headers: { authorization: session.authorizationToken },
    });
    let returnedName;
    try {
      returnedName = decodeURIComponent(response.headers.get("x-bz-file-name"));
    } catch { /* Invalid percent encoding fails the identity check below. */ }
    if (
      response.headers.get("x-bz-file-id") !== ref.fileId ||
      returnedName !== ref.fileName ||
      response.headers.get("x-bz-content-sha1") !== ref.sha1 ||
      response.headers.get("content-length") !== String(ref.size)
    ) {
      await response.body?.cancel();
      invalid();
    }
    const bytes = await boundedBytes(response, ref.size);
    if (
      bytes.length !== ref.size || digest(bytes, "sha1") !== ref.sha1 ||
      digest(bytes, "sha256") !== ref.sha256
    ) invalid();
    return bytes;
  }

  async *versions(prefix) {
    if (
      ![this.#location.snapshots, this.#location.owners].some((value) =>
        prefix === value ||
        (typeof prefix === "string" && prefix.startsWith(value) &&
          this.#key(prefix) > 0)
      )
    ) invalid();
    const session = await this.#session(),
      cursors = new Set(),
      files = new Set();
    let cursor;
    do {
      const page = await this.#api(session, "b2_list_file_versions", {
        bucketId: this.#config.bucketId,
        prefix,
        maxFileCount: 1000,
        ...cursor,
      });
      if (!Array.isArray(page?.files) || page.files.length > 1000) invalid();
      for (const item of page.files) {
        if (
          typeof item?.fileName !== "string" ||
          !item.fileName.startsWith(prefix) ||
          !["upload", "hide", "start"].includes(item.action)
        ) invalid();
        this.#metadata(item, { action: item.action });
        if (files.has(item.fileId) || files.size >= 100000) invalid();
        files.add(item.fileId);
        yield {
          fileName: item.fileName,
          fileId: item.fileId,
          action: item.action,
        };
      }
      if (page.nextFileName === null && page.nextFileId === null) return;
      if (
        typeof page.nextFileName !== "string" ||
        !page.nextFileName.startsWith(prefix) ||
        !token(page.nextFileId)
      ) invalid();
      const identity = JSON.stringify([page.nextFileName, page.nextFileId]);
      if (cursors.has(identity) || cursors.size >= 1000) invalid();
      cursors.add(identity);
      cursor = {
        startFileName: page.nextFileName,
        startFileId: page.nextFileId,
      };
    } while (cursor);
  }

  async deleteExpired(fileName) {
    if (
      this.#config.mode !== "writer" ||
      this.#clock() - this.#key(fileName) <= recoveryPolicy.retentionMs
    ) invalid();
    const session = await this.#session();
    let deleted = 0;
    // Collect each complete inventory before mutation so deletion cannot shift
    // pagination. Re-list every version afterwards; name-level 404 is no proof.
    for (let pass = 0; pass < 3; pass++) {
      const versions = [];
      for await (const item of this.versions(fileName)) {
        if (item.fileName === fileName) versions.push(item);
      }
      if (!versions.length) return { deleted, verifiedAbsent: true };
      if (pass === 2) throw Error("B2 versions remain after deletion.");
      for (const item of versions) {
        try {
          const result = await this.#api(session, "b2_delete_file_version", {
            fileName: item.fileName,
            fileId: item.fileId,
          });
          if (result?.fileName !== fileName || result.fileId !== item.fileId) {
            invalid();
          }
          deleted++;
        } catch (error) {
          if (!error.fileNotPresent) throw error;
          // A competing deletion is accepted only after the complete re-list.
        }
      }
    }
    invalid();
  }

  // Explicit disposable operator test, never a caller-selected archive/name.
  // No financial input or clock override is accepted. Fresh production erasure
  // remains forbidden by deleteExpired. Record a durable intent before uploads;
  // a lost response stops and leaves that named intent for operator inspection.
  async probeEncryptedRoundTrip(recordIntent) {
    if (this.#config.mode !== "writer" || typeof recordIntent !== "function") invalid();
    const nonce = randomUUID(), capturedAt = Date.now();
    const fileName = this.#location.snapshots + capturedAt + "-" + randomUUID() + ".hisaab-service";
    const key = randomBytes(32).toString("hex");
    const plaintext = { format: "hisaab-disposable-b2-probe", nonce };
    const bytes = seal(plaintext, key);
    await recordIntent({ fileName, sha256: digest(bytes, "sha256"), bytes: bytes.length });
    const first = await this.upload(fileName, bytes), second = await this.upload(fileName, bytes);
    if (first.fileId === second.fileId) invalid();
    const session = await this.#session();
    const hidden = this.#metadata(await this.#api(session, "b2_hide_file", {
      bucketId: this.#config.bucketId, fileName,
    }), { fileName, action: "hide" });
    if (open(await this.read(first), key).nonce !== nonce ||
      open(await this.read(second), key).format !== plaintext.format) invalid();
    const expected = new Map([[first.fileId, "upload"], [second.fileId, "upload"], [hidden.fileId, "hide"]]);
    const versions = [];
    for await (const item of this.versions(fileName)) {
      if (item.fileName !== fileName) invalid();
      versions.push(item);
    }
    if (versions.length !== expected.size || versions.some(item => expected.get(item.fileId) !== item.action)) invalid();
    for (const item of versions) {
      const result = await this.#api(session, "b2_delete_file_version", {
        fileName, fileId: item.fileId,
      });
      if (result?.fileName !== fileName || result.fileId !== item.fileId) invalid();
    }
    for await (const item of this.versions(fileName)) {
      if (item.fileName === fileName) throw Error("B2 disposable probe versions remain.");
    }
    return { fileName, ciphertextBytes: bytes.length, uploadedVersions: 2,
      hiddenVersions: 1, deletedVersions: 3, exactIdReadback: true,
      authenticatedDecryption: true, verifiedAbsent: true };
  }

  close() {
    this.#stop.abort();
  }
}
