import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs/promises";
import path from "node:path";
import os from "node:os";
import { createHash } from "node:crypto";
import { rehearseCapture } from "../rehearse-capture.mjs";
import { open } from "../../../supabase/operations/service_backup.mjs";

async function fixture(t) {
  const directory = await fs.mkdtemp(
    path.join(os.tmpdir(), "hisaab-service-rehearsal-"),
  );
  t.after(async () => {
    assert.ok(
      path.resolve(directory).startsWith(path.resolve(os.tmpdir()) + path.sep),
    );
    await fs.rm(directory, { recursive: true, force: true });
  });
  const archive = path.join(
    directory,
    "database-checkpoint-00000000-0000-4000-8000-000000000001.hisaab-database",
  );
  const bytes = Buffer.from("synthetic encrypted checkpoint fixture");
  const digest = createHash("sha256").update(bytes).digest("hex");
  await fs.writeFile(archive, bytes);
  await fs.writeFile(
    archive.replace(".hisaab-database", ".receipt.json"),
    JSON.stringify({
      status: "verified-database-checkpoint",
      projectId: "dbabgqndqrfsjusljmmo",
      archiveSha256: digest,
      rehearsal: { allTableDigestsMatch: true, temporaryClusterRemoved: true },
    }),
  );
  const capture = {
    format: "hisaab-capture-settings-v1",
    recoveryId: "dbabgqndqrfsjusljmmo",
    registryId: "656a2090-8e8a-440e-83a9-cf3127cc5a66",
    endpoint: "https://hisaab-control.jamalarain186.workers.dev",
    archiveKey: "a".repeat(64),
    revocationKey: "b".repeat(64),
    archiveToken: "c".repeat(64),
    b2: {
      accountId: "69a1f9a5824a",
      bucketId: "56292af1efb93aa5a822041a",
      keyId: "synthetic-writer",
      applicationKey: "synthetic-private-writer-key",
      prefix: "hisaab/dbabgqndqrfsjusljmmo/",
      expiresAt: Date.now() + 86400000,
    },
  };
  const request = {
    format: "hisaab-service-rehearsal-v1",
    capture,
    archive,
    checkpointKey: "e".repeat(64),
    operatorToken: "d".repeat(64),
    postgresBin: path.resolve(directory, "tools"),
  };
  const snapshot = {
    format: "hisaab-service-snapshot",
    version: 1,
    createdAt: new Date().toISOString(),
    spaces: [{
      owner_id: "private-synthetic-owner",
      state: { private: "record" },
      restore_epoch: 8,
    }],
    receipts: [],
    revocations: [],
  };
  const journal = { ...snapshot, spaces: [], receipts: [], revocations: [] };
  const files = [];
  let reads = 0, allocations = 0;
  const options = {
    directory,
    read: async () => {
      reads++;
      return {
        observed: {
          status: "healthy",
          checkpoint: snapshot.createdAt,
          snapshot,
        },
        currentJournal: journal,
      };
    },
    allocateEpoch: async (config, token, value) => {
      allocations++;
      assert.equal(config, capture);
      assert.equal(token, request.operatorToken);
      assert.equal(value, snapshot);
      return 9;
    },
    run: async (executable, args, options) => {
      assert.equal(executable, process.execPath);
      assert.ok(args[0].endsWith("rehearse-database.mjs"));
      assert.ok(
        !args.some((v) =>
          v.includes(request.checkpointKey) || v.includes(request.operatorToken)
        ),
      );
      const input = JSON.parse(options.input);
      assert.deepEqual(
        Object.keys(input).sort(),
        ["archive", "key", "postgresBin", "serviceRecovery"].sort(),
      );
      assert.equal(input.key, request.checkpointKey);
      assert.equal(input.serviceRecovery.restoreEpoch, 9);
      assert.ok(!options.input.includes(request.operatorToken));
      files.push(input.serviceRecovery.archive, input.serviceRecovery.journal);
      assert.deepEqual(
        open(await fs.readFile(files[0]), capture.archiveKey),
        snapshot,
      );
      assert.deepEqual(
        open(await fs.readFile(files[1]), capture.archiveKey),
        journal,
      );
      return Buffer.from(
        JSON.stringify({
          status: "verified-local-database-rollback",
          archiveSha256: digest,
          allTableDigestsMatch: true,
          applicationCatalogAndGrantsMatch: true,
          transactionRollbackMatches: true,
          clientFinancialAccessDenied: true,
          temporaryClusterRemoved: true,
          hostedRestore: false,
          privateProviderDiagnostic: "must-not-escape",
          serviceRecovery: {
            projectionsMatch: true,
            receiptsMatch: true,
            revocationUnionMatches: true,
            sessionsAbsent: true,
            verifiedOwnerMappings: 1,
            restoredOwners: 1,
            restoredReceipts: 0,
            restoreEpoch: 9,
            owner: "must-not-escape",
          },
        }),
      );
    },
  };
  return {
    request,
    options,
    files,
    archive,
    bytes,
    calls: () => ({ reads, allocations }),
  };
}

test("rehearsal seals temporary inputs, separates operator allocation, verifies local proof and cleans only its inputs", async (t) => {
  const f = await fixture(t);
  const result = await rehearseCapture(f.request, f.options);
  assert.equal(result.status, "verified-isolated-service-recovery");
  assert.equal(result.releaseReady, false);
  assert.equal(result.hostedDatabaseChanged, false);
  assert.equal(result.nonzeroFinancialRestoreExercised, true);
  assert.ok(!JSON.stringify(result).includes("must-not-escape"));
  for (const file of f.files) {
    await assert.rejects(fs.stat(file), { code: "ENOENT" });
  }
  assert.deepEqual(await fs.readFile(f.archive), f.bytes);
});

test("rehearsal refuses wrong destinations, ambiguous credentials and changed checkpoint before provider access", async (t) => {
  const f = await fixture(t);
  await assert.rejects(
    rehearseCapture({
      ...f.request,
      archive: path.resolve(f.options.directory, "..", "outside"),
    }, f.options),
  );
  await assert.rejects(
    rehearseCapture({
      ...f.request,
      operatorToken: f.request.capture.archiveToken,
    }, f.options),
  );
  await assert.rejects(
    rehearseCapture(
      { ...f.request, databasePassword: "must-not-enter" },
      f.options,
    ),
  );
  await fs.writeFile(f.archive, "changed checkpoint");
  await assert.rejects(rehearseCapture(f.request, f.options));
  assert.deepEqual(f.calls(), { reads: 0, allocations: 0 });
});

test("failed local restoration preserves previous copies and removes its newly created encrypted inputs", async (t) => {
  const f = await fixture(t);
  await assert.rejects(
    rehearseCapture(f.request, {
      ...f.options,
      run: async (executable, args, options) => {
        const input = JSON.parse(options.input);
        f.files.push(
          input.serviceRecovery.archive,
          input.serviceRecovery.journal,
        );
        throw Error("private provider error");
      },
    }),
  );
  for (const file of f.files) {
    await assert.rejects(fs.stat(file), { code: "ENOENT" });
  }
  assert.deepEqual(await fs.readFile(f.archive), f.bytes);
});
