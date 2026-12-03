import test from "node:test";
import assert from "node:assert/strict";
import http from "node:http";
import { createHash } from "node:crypto";
import { S3Client } from "@aws-sdk/client-s3";
import { S3ArchiveStore } from "../s3_archive_store.mjs";
import {
  archiveLocation,
  inspectArchive,
  publishArchive,
  publishIncremental,
  recoveryPolicy,
} from "../recovery_archive.mjs";

test("real S3 SDK transport signs bounded private operations, conditional writes, pagination and deletion", async (t) => {
  const objects = new Map(), calls = [];
  let versioning = "", deny = false;
  const xml = (s) =>
    s.replaceAll("&", "&amp;").replaceAll("<", "&lt;").replaceAll(
      '"',
      "&quot;",
    );
  const server = http.createServer(async (req, res) => {
    try {
      const url = new URL(req.url, "http://localhost");
      const key = decodeURIComponent(
        url.pathname.slice("/private-bucket/".length),
      );
      calls.push({ method: req.method, key, auth: req.headers.authorization });
      const error = (status, code) => {
        res.writeHead(status, { "Content-Type": "application/xml" });
        res.end(`<Error><Code>${code}</Code></Error>`);
      };
      if (deny) {
        error(403, "AccessDenied");
        return;
      }
      if (url.searchParams.has("versioning")) {
        res.end(
          `<VersioningConfiguration xmlns="http://s3.amazonaws.com/doc/2006-03-01/">${
            versioning ? `<Status>${versioning}</Status>` : ""
          }</VersioningConfiguration>`,
        );
        return;
      }
      if (url.searchParams.get("list-type") === "2") {
        const prefix = url.searchParams.get("prefix"),
          offset = Number(url.searchParams.get("continuation-token") ?? 0);
        const keys = [...objects.keys()].filter((k) => k.startsWith(prefix))
          .sort();
        const item = keys[offset];
        res.end(
          `<ListBucketResult xmlns="http://s3.amazonaws.com/doc/2006-03-01/"><IsTruncated>${
            offset + 1 < keys.length
          }</IsTruncated>${
            offset + 1 < keys.length
              ? `<NextContinuationToken>${offset + 1}</NextContinuationToken>`
              : ""
          }${
            item
              ? `<Contents><Key>${xml(item)}</Key><Size>${
                objects.get(item).bytes.length
              }</Size></Contents>`
              : ""
          }</ListBucketResult>`,
        );
        return;
      }
      if (req.method === "PUT") {
        const old = objects.get(key);
        if (
          req.headers["if-none-match"] === "*"
            ? !!old
            : !old || req.headers["if-match"] !== old.etag
        ) {
          error(412, "PreconditionFailed");
          return;
        }
        const chunks = [];
        for await (const chunk of req) chunks.push(chunk);
        const bytes = Buffer.concat(chunks),
          etag = `"${createHash("md5").update(bytes).digest("hex")}"`;
        objects.set(key, { bytes, etag });
        res.writeHead(200, { ETag: etag });
        res.end();
        return;
      }
      if (req.method === "DELETE") {
        objects.delete(key);
        res.writeHead(204);
        res.end();
        return;
      }
      const object = objects.get(key);
      if (!object) {
        error(404, "NoSuchKey");
        return;
      }
      res.writeHead(200, {
        "Content-Length": object.bytes.length,
        ETag: object.etag,
      });
      res.end(object.bytes);
    } catch {
      res.writeHead(500);
      res.end();
    }
  });
  await new Promise((r) => server.listen(0, "127.0.0.1", r));
  t.after(() => {
    server.closeAllConnections();
    server.close();
  });
  const store = new S3ArchiveStore({
    bucket: "private-bucket",
    region: "us-east-1",
    accessKeyId: "synthetic-id",
    secretAccessKey: "synthetic-secret",
  });
  store.close();
  // Production constructor rejects HTTP; only the synthetic test client uses localhost.
  store.client = new S3Client({
    endpoint: `http://127.0.0.1:${server.address().port}`,
    region: "us-east-1",
    forcePathStyle: true,
    maxAttempts: 1,
    credentials: {
      accessKeyId: "synthetic-id",
      secretAccessKey: "synthetic-secret",
    },
    requestChecksumCalculation: "WHEN_REQUIRED",
    responseChecksumValidation: "WHEN_REQUIRED",
  });
  t.after(() => store.close());
  const now = Date.now(), recoveryId = "test-service", key = "2a".repeat(32);
  const expiredKey = `${archiveLocation(recoveryId).snapshots}${
    now - recoveryPolicy.retentionMs - 1
  }-00000000-0000-4000-8000-000000000001.hisaab-service`;
  await store.put(expiredKey, Buffer.from("expired"), { absent: true });
  const snapshot = {
    format: "hisaab-service-snapshot",
    version: 1,
    createdAt: new Date(now).toISOString(),
    spaces: [],
    receipts: [],
    revocations: [],
  };
  const result = await publishArchive({ store, key, recoveryId, snapshot });
  assert.equal(result.status, "healthy");
  assert.equal(result.expiredRemoved, 1);
  assert.deepEqual(
    (await inspectArchive({ store, key, recoveryId, full: true })).snapshot,
    snapshot,
  );
  assert.ok(
    calls.every((c) =>
      c.auth?.startsWith("AWS4-HMAC-SHA256 Credential=synthetic-id/")
    ),
  );
  const owner = "11111111-1111-4111-8111-111111111111", at = Date.now() + 1;
  const marker = {
    owner_id: owner,
    cursor: "0",
    restore_epoch: 1,
    receipt_count: "0",
  };
  const space = {
    owner_id: owner,
    cursor: "0",
    restore_epoch: 1,
    state: null,
    updated_at: new Date(at).toISOString(),
  };
  const capture = (time, spaces) => ({
    format: "hisaab-recovery-delta",
    version: 1,
    createdAt: new Date(time).toISOString(),
    markers: [marker],
    spaces,
    receipts: [],
    revocations: [],
  });
  await publishIncremental({
    store,
    key,
    recoveryId,
    clock: () => at,
    captureChanges: async () => capture(at, [space]),
  });
  const reused = await publishIncremental({
    store,
    key,
    recoveryId,
    clock: () => at + 1000,
    captureChanges: async () => capture(at + 1000, []),
  });
  assert.equal(reused.reusedOwners, 1);
  assert.deepEqual(
    (await inspectArchive({
      store,
      key,
      recoveryId,
      now: at + 1000,
      full: true,
    })).snapshot.spaces,
    [space],
  );
  const pointer = await store.get(archiveLocation(recoveryId).head);
  assert.deepEqual(await store.head(archiveLocation(recoveryId).head), {
    etag: pointer.etag,
    bytes: pointer.bytes.length,
  });
  assert.equal(await store.head("missing-object"), null);
  await assert.rejects(
    store.put(archiveLocation(recoveryId).head, pointer.bytes, {
      etag: '"stale"',
    }),
  );
  await assert.rejects(
    store.put(archiveLocation(recoveryId).head, pointer.bytes, {
      absent: true,
    }),
  );
  await assert.rejects(store.put("anything", pointer.bytes));
  for (const status of ["Enabled", "Suspended"]) {
    versioning = status;
    await assert.rejects(store.assertUnversioned());
    await assert.rejects(store.assertSafeStorage());
  }
  deny = true;
  await assert.rejects(store.get("denied-object"));
  await assert.rejects(store.head("denied-object"));
  assert.throws(() =>
    new S3ArchiveStore({
      bucket: "x",
      region: "x",
      accessKeyId: "x",
      secretAccessKey: "x",
      endpoint: "http://example.com",
    })
  );
});
