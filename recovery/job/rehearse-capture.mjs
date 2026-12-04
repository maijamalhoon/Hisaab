import fs from "node:fs/promises";
import path from "node:path";
import { createHash, randomUUID } from "node:crypto";
import { fileURLToPath } from "node:url";
import { captureSettings, readCaptureArchive } from "./capture-settings.mjs";
import {
  checkpointAge,
  seal,
} from "../../supabase/operations/service_backup.mjs";
import { runTool } from "../../supabase/operations/database_checkpoint.mjs";
import { B2ArchiveVersions } from "../../supabase/operations/b2_archive_versions.mjs";
import { D1ControlStore } from "../../supabase/functions/_shared/d1_control_store.mjs";
import { B2D1ArchiveStore } from "../../supabase/operations/b2_d1_archive_store.mjs";
import { allocateRestoreEpoch } from "../../supabase/operations/recovery_archive.mjs";

const fail = () => {
  throw Error("Isolated service recovery rehearsal failed.");
};
const sha = (bytes) => createHash("sha256").update(bytes).digest("hex");

async function allocate(config, token, snapshot) {
  const signal = AbortSignal.timeout(30000);
  const b2 = new B2ArchiveVersions({
    accountId: config.b2.accountId,
    bucketId: config.b2.bucketId,
    applicationKeyId: config.b2.keyId,
    applicationKey: config.b2.applicationKey,
    recoveryId: config.recoveryId,
    mode: "writer",
    signal,
  });
  const control = new D1ControlStore({
    endpoint: config.endpoint,
    recoveryId: config.recoveryId,
    registryId: config.registryId,
    role: "operator",
    token,
    signal,
  });
  const store = new B2D1ArchiveStore({
    b2,
    control,
    key: config.archiveKey,
    recoveryId: config.recoveryId,
  });
  try {
    return await allocateRestoreEpoch({
      store,
      key: config.archiveKey,
      recoveryId: config.recoveryId,
      snapshot,
    });
  } finally {
    store.close();
  }
}

export async function rehearseCapture(request, {
  directory = path.resolve(
    process.env.LOCALAPPDATA ?? "",
    "Hisaab",
    "Operations",
  ),
  read = readCaptureArchive,
  allocateEpoch = allocate,
  run = runTool,
  observe = () => {},
} = {}) {
  if (
    request?.format !== "hisaab-service-rehearsal-v1" ||
    Object.keys(request).sort().join() !==
      [
        "format",
        "capture",
        "archive",
        "checkpointKey",
        "operatorToken",
        "postgresBin",
      ].sort().join()
  ) fail();
  const config = request.capture;
  captureSettings(config);
  if (
    !/^[a-f0-9]{64}$/.test(request.checkpointKey ?? "") ||
    !/^[a-f0-9]{64}$/.test(request.operatorToken ?? "") ||
    new Set([
        request.checkpointKey,
        request.operatorToken,
        config.archiveKey,
        config.archiveToken,
        config.revocationKey,
      ]).size !== 5 ||
    typeof request.archive !== "string" ||
    !path.isAbsolute(request.postgresBin ?? "")
  ) fail();
  const archive = path.resolve(request.archive);
  if (
    path.dirname(archive) !== directory ||
    !/^database-checkpoint-[a-f0-9-]{36}\.hisaab-database$/.test(
      path.basename(archive),
    ) ||
    (await fs.lstat(archive)).isSymbolicLink()
  ) fail();
  const receiptFile = archive.replace(".hisaab-database", ".receipt.json");
  if ((await fs.lstat(receiptFile)).isSymbolicLink()) fail();
  const receipt = JSON.parse(await fs.readFile(receiptFile, "utf8"));
  if (
    receipt.status !== "verified-database-checkpoint" ||
    receipt.projectId !== config.recoveryId ||
    receipt.archiveSha256 !== sha(await fs.readFile(archive)) ||
    receipt.rehearsal?.allTableDigestsMatch !== true ||
    receipt.rehearsal?.temporaryClusterRemoved !== true
  ) fail();
  observe("archive-full-readback");
  const { observed, currentJournal } = await read(config);
  if (
    observed.status !== "healthy" ||
    checkpointAge(observed.snapshot) > 3600000 ||
    checkpointAge(currentJournal) > 3600000
  ) fail();
  observe("independent-epoch");
  const epoch = await allocateEpoch(
    config,
    request.operatorToken,
    observed.snapshot,
  );
  const id = randomUUID(), written = [];
  const serviceFile = path.join(
    directory,
    `service-rehearsal-${id}.hisaab-service`,
  );
  const journalFile = path.join(
    directory,
    `service-rehearsal-${id}-revocations.hisaab-service`,
  );
  try {
    for (
      const [file, value] of [[serviceFile, observed.snapshot], [
        journalFile,
        currentJournal,
      ]]
    ) {
      const handle = await fs.open(file, "wx", 0o600);
      written.push(file);
      try {
        await handle.writeFile(seal(value, config.archiveKey));
        await handle.sync();
      } finally {
        await handle.close();
      }
    }
    observe("isolated-restore");
    const report = JSON.parse(
      (await run(process.execPath, [
        fileURLToPath(
          new URL(
            "../../experiments/backend/rehearse-database.mjs",
            import.meta.url,
          ),
        ),
      ], {
        input: JSON.stringify({
          archive,
          key: request.checkpointKey,
          postgresBin: request.postgresBin,
          serviceRecovery: {
            archive: serviceFile,
            journal: journalFile,
            key: config.archiveKey,
            restoreEpoch: epoch,
          },
        }),
        timeout: 120000,
        maximum: 65536,
      })).toString(),
    );
    const proof = report.serviceRecovery;
    if (
      report.status !== "verified-local-database-rollback" ||
      report.archiveSha256 !== receipt.archiveSha256 ||
      ![
        "allTableDigestsMatch",
        "applicationCatalogAndGrantsMatch",
        "transactionRollbackMatches",
        "clientFinancialAccessDenied",
        "temporaryClusterRemoved",
      ].every((k) => report[k] === true) ||
      report.hostedRestore !== false || !proof ||
      ![
        "projectionsMatch",
        "receiptsMatch",
        "revocationUnionMatches",
        "sessionsAbsent",
      ].every((k) => proof[k] === true) ||
      proof.restoreEpoch !== epoch ||
      ![
        proof.restoredOwners,
        proof.restoredReceipts,
        proof.verifiedOwnerMappings,
      ].every((n) => Number.isSafeInteger(n) && n >= 0)
    ) fail();
    const result = {
      status: "verified-isolated-service-recovery",
      checkpoint: observed.checkpoint,
      checkpointArchiveSha256: receipt.archiveSha256,
      ...Object.fromEntries(
        [
          "projectionsMatch",
          "receiptsMatch",
          "revocationUnionMatches",
          "sessionsAbsent",
          "verifiedOwnerMappings",
          "restoredOwners",
          "restoredReceipts",
          "restoreEpoch",
        ].map((k) => [k, proof[k]]),
      ),
      temporaryClusterRemoved: true,
      hostedDatabaseChanged: false,
      independentEpochAllocated: true,
      plaintextExportWritten: false,
      temporaryDatabaseProtection: "owner-only-directory",
      nonzeroFinancialRestoreExercised: proof.restoredOwners > 0,
      releaseReady: false,
    };
    await fs.writeFile(
      path.join(directory, `service-restore-${id}.receipt.json`),
      JSON.stringify(result, null, 2),
      { flag: "wx", mode: 0o600 },
    );
    return result;
  } finally {
    // Only these newly created encrypted inputs; never prior copies or clusters.
    for (const file of written) {
      if (
        path.dirname(file) !== directory ||
        ![serviceFile, journalFile].includes(file) ||
        (await fs.lstat(file)).isSymbolicLink()
      ) fail();
      await fs.unlink(file);
    }
  }
}
