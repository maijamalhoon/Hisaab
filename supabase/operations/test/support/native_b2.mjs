import test from "node:test";
import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { B2ArchiveVersions } from "../../b2_archive_versions.mjs";
import { archiveLocation, recoveryPolicy } from "../../recovery_format.mjs";
import { maxArchiveBytes, seal } from "../../service_backup.mjs";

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
    const url = new URL(input), method = url.pathname.startsWith("/b2api/v4/b2_upload_file")
      ? "b2_upload_file" : url.pathname.split("/").at(-1);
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
          "https://pod-000-1005-03.backblaze.com/b2api/v4/b2_upload_file/bucket/c001_v0001007_t0042",
      });
    }
    if (url.pathname.startsWith("/b2api/v4/b2_upload_file")) {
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
    if (method === "b2_hide_file") {
      return json(this.add(body.fileName, Buffer.alloc(0), "hide"));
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

export { NativeB2 };
