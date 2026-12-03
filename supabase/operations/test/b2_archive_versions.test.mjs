import test from "node:test";
import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { B2ArchiveVersions } from "../b2_archive_versions.mjs";
import { archiveLocation, recoveryPolicy } from "../recovery_format.mjs";
import { maxArchiveBytes, seal } from "../service_backup.mjs";

const now = Date.parse("2026-12-03T08:00:00Z");
const location = archiveLocation("synthetic-pilot");
const name = (at = now, suffix = "00000000-0000-4000-8000-000000000001") =>
  `${location.owners}${at}-${suffix}.hisaab-service`;
const sha1 = (bytes) => createHash("sha1").update(bytes).digest("hex");
const json = (value, status = 200) =>
  new Response(JSON.stringify(value), { status });

class NativeB2 {
  calls = [];
  files = new Map();
  id = 0;
  pageSize = 1000;
  retainDeleted = false;
  intercept;
  auth = {
    accountId: "account",
    authorizationToken: "private-account-token",
    apiInfo: {
      storageApi: {
        apiUrl: "https://api001.backblazeb2.com",
        downloadUrl: "https://f001.backblazeb2.com",
        allowed: {
          buckets: [{ id: "bucket", name: "private-archive" }],
          capabilities: [
            "listBuckets",
            "listFiles",
            "readFiles",
            "readBucketRetentions",
            "readBucketReplications",
            "readBucketLifecycleRules",
            "writeFiles",
            "deleteFiles",
          ],
          namePrefix: location.prefix,
        },
      },
    },
  };
  bucket = {
    accountId: "account",
    bucketId: "bucket",
    bucketType: "allPrivate",
    fileLockConfiguration: {
      isClientAuthorizedToRead: true,
      value: {
        defaultRetention: { mode: null, period: null },
        isFileLockEnabled: false,
      },
    },
    replicationConfiguration: {
      asReplicationSource: null,
      asReplicationDestination: null,
    },
    lifecycleRules: [],
  };
  add(
    fileName,
    bytes = Buffer.from("encrypted synthetic archive"),
    action = "upload",
  ) {
    const item = {
      accountId: "account",
      bucketId: "bucket",
      action,
      fileName,
      fileId: `version_${++this.id}`,
      uploadTimestamp: now,
      contentLength: action === "upload" ? bytes.length : 0,
      contentSha1: action === "upload" ? sha1(bytes) : null,
    };
    this.files.set(item.fileId, { item, bytes: Buffer.from(bytes) });
    return item;
  }
  fetch = async (input, options = {}) => {
    const url = new URL(input), method = url.pathname.split("/").at(-1);
    const body = typeof options.body === "string"
      ? JSON.parse(options.body)
      : options.body;
    const call = { url, method, options, body };
    this.calls.push(call);
    assert.equal(options.redirect, "error");
    assert.ok(options.signal instanceof AbortSignal);
    const intercepted = await this.intercept?.(call);
    if (intercepted) return intercepted;
    if (method === "b2_authorize_account") return json(this.auth);
    if (method === "b2_list_buckets") {
      assert.deepEqual(body, { accountId: "account", bucketId: "bucket" });
      return json({ buckets: [this.bucket] });
    }
    if (method === "b2_get_upload_url") {
      return json({
        bucketId: "bucket",
        authorizationToken: "private-upload-token",
        uploadUrl:
          "https://pod-000-1005-03.backblaze.com/b2api/v4/b2_upload_file?bucket=bucket",
      });
    }
    if (method === "b2_upload_file") {
      assert.equal(options.headers.authorization, "private-upload-token");
      assert.equal(options.headers["content-length"], String(body.length));
      assert.equal(options.headers["x-bz-content-sha1"], sha1(body));
      return json(
        this.add(decodeURIComponent(options.headers["x-bz-file-name"]), body),
      );
    }
    if (method === "b2_get_file_info") {
      const file = this.files.get(body.fileId);
      return file ? json(file.item) : json({ code: "file_not_present" }, 400);
    }
    if (method === "b2_download_file_by_id") {
      const file = this.files.get(url.searchParams.get("fileId"));
      if (!file) return json({ code: "file_not_present" }, 404);
      return new Response(file.bytes, {
        headers: {
          "x-bz-file-id": file.item.fileId,
          "x-bz-file-name": encodeURIComponent(file.item.fileName),
          "x-bz-content-sha1": file.item.contentSha1,
          "content-length": String(file.bytes.length),
        },
      });
    }
    if (method === "b2_list_file_versions") {
      const all = [...this.files.values()].map((file) => file.item)
        .filter((item) => item.fileName.startsWith(body.prefix));
      const start = body.startFileId
        ? all.findIndex((item) => item.fileId === body.startFileId)
        : 0;
      assert.ok(start >= 0);
      if (body.startFileId) {
        assert.equal(body.startFileName, all[start].fileName);
      }
      const files = all.slice(start, start + this.pageSize),
        next = all[start + files.length];
      return json({
        files,
        nextFileName: next?.fileName ?? null,
        nextFileId: next?.fileId ?? null,
      });
    }
    if (method === "b2_delete_file_version") {
      const file = this.files.get(body.fileId);
      if (!file) return json({ code: "file_not_present" }, 400);
      assert.equal(body.fileName, file.item.fileName);
      assert.equal(Object.hasOwn(body, "bypassGovernance"), false);
      if (!this.retainDeleted) this.files.delete(body.fileId);
      return json({ fileName: body.fileName, fileId: body.fileId });
    }
    assert.fail(`Unexpected API method ${method}`);
  };
  client(options = {}) {
    return new B2ArchiveVersions({
      accountId: "account",
      bucketId: "bucket",
      applicationKeyId: "scoped-key",
      applicationKey: "synthetic-private-key",
      recoveryId: "synthetic-pilot",
      mode: "writer",
      fetch: this.fetch,
      clock: () => now,
      ...options,
    });
  }
}

test("B2 preflight requires exact account/bucket/prefix, narrow capabilities and private deletable bucket", async () => {
  const bad = [
    (f) => f.auth.accountId = "other",
    (f) => f.auth.apiInfo.storageApi.allowed.buckets.push({ id: "other" }),
    (f) => f.auth.apiInfo.storageApi.allowed.buckets = null,
    (f) => f.auth.apiInfo.storageApi.allowed.namePrefix = "hisaab/",
    (f) => f.auth.apiInfo.storageApi.allowed.capabilities.push("writeBuckets"),
    (f) => f.auth.apiInfo.storageApi.allowed.capabilities = ["readFiles"],
    (f) => f.bucket.bucketId = "other",
    (f) => f.bucket.bucketType = "allPublic",
    (f) => f.bucket.fileLockConfiguration.isClientAuthorizedToRead = false,
    (f) => f.bucket.fileLockConfiguration.value.isFileLockEnabled = true,
    (f) =>
      f.bucket.fileLockConfiguration.value.defaultRetention.mode = "governance",
    (f) => delete f.bucket.replicationConfiguration,
    (f) =>
      f.bucket.replicationConfiguration.asReplicationSource = {
        replicationRules: [],
      },
    (f) => delete f.bucket.lifecycleRules,
  ];
  for (const mutate of bad) {
    const fake = new NativeB2();
    mutate(fake);
    await assert.rejects(fake.client().inspect(), /validation failed/);
  }
  const fake = new NativeB2();
  const result = await fake.client().inspect();
  assert.deepEqual(result.lifecycleRules, []); // Not a retention-readiness claim.
  assert.equal(result.prefix, location.prefix);
  assert.equal("authorizationToken" in result, false);
});

test("B2 checks the replication read-authorization envelope and refuses filtered or enabled settings", async () => {
  const good = new NativeB2();
  good.bucket.replicationConfiguration = {
    isClientAuthorizedToRead: true,
    value: { asReplicationSource: null, asReplicationDestination: null },
  };
  await good.client().inspect();
  const explicitlyEmpty = new NativeB2();
  explicitlyEmpty.bucket.replicationConfiguration = {
    isClientAuthorizedToRead: true,
    value: null,
  };
  await explicitlyEmpty.client().inspect();
  for (
    const config of [
      { isClientAuthorizedToRead: false, value: null },
      { value: null },
      { isClientAuthorizedToRead: true },
      { isClientAuthorizedToRead: true, value: {} },
      {
        isClientAuthorizedToRead: true,
        value: {
          asReplicationSource: { replicationRules: [] },
          asReplicationDestination: null,
        },
      },
    ]
  ) {
    const fake = new NativeB2();
    fake.bucket.replicationConfiguration = config;
    await assert.rejects(fake.client().inspect());
  }
});

test("B2 provider URL validation never forwards tokens to foreign, insecure or redirected hosts", async () => {
  for (
    const apiUrl of [
      "http://api001.backblazeb2.com",
      "https://evil.test",
      "https://backblazeb2.com.evil.test",
      "https://user:pass@api001.backblazeb2.com",
      "https://api001.backblazeb2.com:444",
      "https://api001.backblazeb2.com/path",
    ]
  ) {
    const fake = new NativeB2();
    fake.auth.apiInfo.storageApi.apiUrl = apiUrl;
    await assert.rejects(fake.client().inspect());
    assert.equal(fake.calls.length, 1);
  }
  const fake = new NativeB2();
  fake.intercept = (call) =>
    call.method === "b2_get_upload_url"
      ? json({
        bucketId: "bucket",
        uploadUrl: "https://evil.test/b2api/v4/b2_upload_file",
        authorizationToken: "secret",
      })
      : undefined;
  await assert.rejects(fake.client().upload(name(), Buffer.from("ciphertext")));
  assert.equal(
    fake.calls.some((call) => call.url.hostname === "evil.test"),
    false,
  );
});

test("B2 upload returns a frozen SHA-256 reference only after exact file-ID readback", async () => {
  const fake = new NativeB2(), client = fake.client();
  const bytes = seal(
    { synthetic: "private", amount: "9007199254740993" },
    "ab".repeat(32),
  );
  fake.intercept = (call) => {
    if (call.method === "b2_get_file_info") {
      fake.add(name(), Buffer.from("newer wrong version"));
    }
  };
  const ref = await client.upload(name(), bytes);
  assert.ok(Object.isFrozen(ref));
  assert.equal(ref.fileId, "version_1");
  assert.deepEqual(await client.read(ref), bytes);
  assert.equal(
    fake.calls.filter((call) => call.method === "b2_download_file_by_id")
      .every((call) => call.url.searchParams.get("fileId") === "version_1"),
    true,
  );
  assert.equal(typeof client.assertUnversioned, "undefined");
  assert.equal(typeof client.put, "undefined"); // Cannot silently stand in for CAS.
});

test("B2 read rejects substituted IDs, names, sizes, SHA-1 and ciphertext hashes", async () => {
  for (
    const mutation of [
      "id",
      "name",
      "size",
      "sha1",
      "bytes",
      "sha256",
      "metadata",
    ]
  ) {
    const fake = new NativeB2(), client = fake.client();
    let ref = await client.upload(name(), Buffer.from("original ciphertext"));
    if (mutation === "sha256") ref = { ...ref, sha256: "ff".repeat(32) };
    fake.intercept = (call) => {
      if (call.method === "b2_get_file_info" && mutation === "metadata") {
        return json({
          ...fake.files.get(ref.fileId).item,
          fileName: name(now - 1),
        });
      }
      if (call.method !== "b2_download_file_by_id") return;
      const bytes = mutation === "bytes"
        ? Buffer.from("replaced ciphertext")
        : fake.files.get(ref.fileId).bytes;
      return new Response(bytes, {
        headers: {
          "x-bz-file-id": mutation === "id" ? "other" : ref.fileId,
          "x-bz-file-name": encodeURIComponent(
            mutation === "name" ? name(now - 1) : ref.fileName,
          ),
          "x-bz-content-sha1": mutation === "sha1" ? "00".repeat(20) : ref.sha1,
          "content-length": String(
            mutation === "size" ? bytes.length + 1 : bytes.length,
          ),
        },
      });
    };
    await assert.rejects(client.read(ref));
  }
});

test("B2 reader credentials cannot upload/delete and foreign references fail before network access", async () => {
  const fake = new NativeB2();
  const ref = await fake.client().upload(name(), Buffer.from("ciphertext"));
  fake.auth.apiInfo.storageApi.allowed.capabilities = fake.auth.apiInfo
    .storageApi.allowed.capabilities.filter((c) =>
      !["writeFiles", "deleteFiles"].includes(c)
    );
  const reader = fake.client({ mode: "reader" });
  assert.deepEqual(await reader.read(ref), Buffer.from("ciphertext"));
  const before = fake.calls.length;
  await assert.rejects(reader.upload(name(), Buffer.from("ciphertext")));
  await assert.rejects(
    reader.deleteExpired(name(now - recoveryPolicy.retentionMs - 1)),
  );
  for (
    const change of [
      { accountId: "other" },
      { bucketId: "other" },
      { fileName: location.head },
      { fileName: name().replace("synthetic-pilot", "another-pilot") },
      { size: maxArchiveBytes + 1 },
    ]
  ) {
    await assert.rejects(reader.read({ ...ref, ...change }));
  }
  assert.equal(fake.calls.length, before);
});

test("B2 listing preserves every upload/hide/unfinished version across paired cursors", async () => {
  const fake = new NativeB2();
  fake.pageSize = 1;
  fake.add(name());
  fake.add(name());
  fake.add(name(), Buffer.alloc(0), "hide");
  fake.add(name(), Buffer.alloc(0), "start");
  const listed = await Array.fromAsync(fake.client().versions(location.owners));
  assert.deepEqual(listed.map((item) => item.action), [
    "upload",
    "upload",
    "hide",
    "start",
  ]);
  assert.equal(new Set(listed.map((item) => item.fileId)).size, 4);
  const pages = fake.calls.filter((call) =>
    call.method === "b2_list_file_versions"
  );
  assert.equal(pages.length, 4);
  assert.equal(pages[1].body.startFileId, "version_2");
  assert.equal(pages[1].body.startFileName, name());
});

test("B2 inventory fails on looping/partial cursors, duplicate IDs, foreign keys and unknown actions", async () => {
  for (const mode of ["loop", "half", "duplicate", "foreign", "action"]) {
    const fake = new NativeB2(), item = fake.add(name());
    fake.intercept = (call) => {
      if (call.method !== "b2_list_file_versions") return;
      return json({
        files: mode === "loop" ? [] : [
          {
            ...item,
            ...(mode === "foreign" ? { fileName: location.head } : {}),
            ...(mode === "action" ? { action: "folder" } : {}),
          },
          ...(mode === "duplicate" ? [item] : []),
        ],
        nextFileName: ["loop", "half"].includes(mode) ? name() : null,
        nextFileId: mode === "loop" ? "cursor" : null,
      });
    };
    await assert.rejects(
      Array.fromAsync(fake.client().versions(location.owners)),
    );
  }
});

test("B2 expired deletion removes all paginated versions including hidden and unfinished copies", async () => {
  const fake = new NativeB2(),
    expired = name(now - recoveryPolicy.retentionMs - 1);
  fake.pageSize = 1;
  fake.add(expired);
  fake.add(expired);
  fake.add(expired, Buffer.alloc(0), "hide");
  fake.add(expired, Buffer.alloc(0), "start");
  fake.add(name());
  const result = await fake.client().deleteExpired(expired);
  assert.deepEqual(result, { deleted: 4, verifiedAbsent: true });
  assert.equal(fake.files.size, 1);
  assert.equal([...fake.files.values()][0].item.fileName, name());
  assert.equal(
    fake.calls.filter((call) => call.method === "b2_delete_file_version")
      .length,
    4,
  );
});

test("B2 cannot report deletion success while any exact version remains", async () => {
  const fake = new NativeB2(),
    expired = name(now - recoveryPolicy.retentionMs - 1);
  fake.add(expired);
  fake.retainDeleted = true;
  await assert.rejects(fake.client().deleteExpired(expired), /versions remain/);
  assert.equal(fake.files.size, 1);
  const recent = new NativeB2();
  await assert.rejects(recent.client().deleteExpired(name()));
  await assert.rejects(recent.client().deleteExpired(location.head));
  assert.equal(recent.calls.length, 0);
});

test("B2 interrupted deletion retries inventory without losing remaining older versions", async () => {
  const fake = new NativeB2(),
    expired = name(now - recoveryPolicy.retentionMs - 1);
  fake.add(expired);
  fake.add(expired);
  fake.add(expired, Buffer.alloc(0), "hide");
  let fail = true;
  fake.intercept = (call) => {
    if (call.method === "b2_delete_file_version" && fail) {
      fake.files.delete(call.body.fileId);
      fail = false;
      throw Error("Lost acknowledgement including private-account-token");
    }
  };
  await assert.rejects(
    fake.client().deleteExpired(expired),
    (error) => error.message === "B2 request failed.",
  );
  assert.equal(fake.files.size, 2);
  assert.deepEqual(await fake.client().deleteExpired(expired), {
    deleted: 2,
    verifiedAbsent: true,
  });
});

test("B2 401/403/quota/outage/unknown 404 are failures, never absent or success", async () => {
  for (const status of [401, 403, 429, 503, 404]) {
    const fake = new NativeB2();
    fake.intercept = () =>
      json({ code: "unavailable", message: "sensitive details" }, status);
    await assert.rejects(
      fake.client().inspect(),
      (error) =>
        error.status === status && !error.message.includes("sensitive") &&
        !error.fileNotPresent,
    );
  }
});

test("B2 rejects oversized metadata and a closed/cancelled client without a new request", async () => {
  const fake = new NativeB2();
  fake.intercept = () =>
    new Response("{}", { headers: { "content-length": "999999999" } });
  await assert.rejects(
    fake.client().inspect(),
    /metadata could not be verified/,
  );
  const other = new NativeB2(), client = other.client();
  await client.inspect();
  client.close();
  const before = other.calls.length;
  await assert.rejects(client.inspect());
  assert.equal(other.calls.length, before);
  await assert.rejects(
    other.client().upload(name(now - 3600001), Buffer.from("old archive")),
  );
});
