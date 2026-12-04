import pg from "pg";
import fs from "node:fs/promises";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { databaseTls } from "./database_tls.mjs";
import {
  checkpointProject,
  digest,
  openCheckpoint,
  runTool,
} from "./database_checkpoint.mjs";
import {
  provisionArchiveWorker,
  verifyArchiveLogin,
  verifyPersistedArchiveCandidate,
} from "./archive_worker_access.mjs";
let db, phase = "input";
try {
  let input = "";
  for await (const chunk of process.stdin) {
    input += chunk;
    if (Buffer.byteLength(input) > 16384) throw Error();
  }
  const config = JSON.parse(input);
  input = "";
  const directory = path.resolve(
    process.env.LOCALAPPDATA ?? "",
    "Hisaab",
    "Operations",
  );
  if (
    config.projectId !== checkpointProject ||
    typeof config.operatorPassword !== "string" ||
    !config.operatorPassword.length || config.operatorPassword.length > 4096 ||
    !/^[a-f0-9]{64}$/.test(config.workerPassword ?? "") ||
    !/^[a-f0-9]{64}$/.test(config.checkpointKey ?? "") ||
    path.dirname(path.resolve(config.archiveFile ?? "")) !== directory ||
    !/^database-checkpoint-[a-f0-9-]{36}\.hisaab-database$/.test(
      path.basename(config.archiveFile),
    )
  ) throw Error();
  phase = "owner-escrow";
  if (process.platform !== "win32") throw Error();
  const ownerReceipt = JSON.parse(
    (await runTool("pwsh.exe", [
      "-NoProfile",
      "-File",
      fileURLToPath(new URL("./recovery-note.ps1", import.meta.url)),
      "-Action",
      "VerifyReceipt",
    ], {
      env: { ...process.env, NODE_OPTIONS: "", NODE_DEBUG: "" },
      maximum: 8192,
      timeout: 15000,
    })).toString(),
  );
  if (
    ownerReceipt.status !== "owner-note-readback-verified" ||
    ownerReceipt.projectId !== checkpointProject ||
    ownerReceipt.registryId !== "656a2090-8e8a-440e-83a9-cf3127cc5a66" ||
    ownerReceipt.independentSaveOwnerAttested !== true
  ) throw Error();
  phase = "persisted-candidate";
  const candidateFile = path.join(
    directory,
    "hisaab-archive-database-v1.dpapi.json",
  );
  const candidateStat = await fs.lstat(candidateFile);
  if (
    candidateStat.isSymbolicLink() || !candidateStat.isFile() ||
    candidateStat.size > 16384
  ) throw Error();
  verifyPersistedArchiveCandidate(
    JSON.parse(await fs.readFile(candidateFile, "utf8")),
    config.workerPassword,
    config.expiresAt,
  );
  phase = "checkpoint";
  const archive = path.resolve(config.archiveFile);
  const receiptFile = archive.replace(".hisaab-database", ".receipt.json");
  if (
    (await fs.lstat(archive)).isSymbolicLink() ||
    (await fs.stat(archive)).size > 96 * 1024 * 1024 ||
    (await fs.lstat(receiptFile)).isSymbolicLink() ||
    (await fs.stat(receiptFile)).size > 65536
  ) throw Error();
  const bytes = await fs.readFile(archive),
    checkpoint = openCheckpoint(bytes, config.checkpointKey);
  const receipt = JSON.parse(await fs.readFile(receiptFile, "utf8"));
  config.checkpointKey = "";
  if (
    receipt.status !== "verified-database-checkpoint" ||
    receipt.projectId !== checkpointProject ||
    receipt.archiveSha256 !== digest(bytes) ||
    receipt.capturedAt !== checkpoint.capturedAt ||
    receipt.rehearsal?.archiveSha256 !== digest(bytes) ||
    ![
      "allTableDigestsMatch",
      "applicationCatalogAndGrantsMatch",
      "clientFinancialAccessDenied",
      "transactionRollbackMatches",
      "temporaryClusterRemoved",
    ].every((field) => receipt.rehearsal[field] === true) ||
    JSON.stringify(receipt.rehearsal.migrations) !== "[]"
  ) throw Error();
  checkpoint.dump = "";
  phase = "connection";
  const connection = {
    host: "aws-0-ap-northeast-2.pooler.supabase.com",
    port: 5432,
    database: "postgres",
    ssl: databaseTls(),
    connectionTimeoutMillis: 15000,
    query_timeout: 25000,
    application_name: "hisaab-restricted-archive-provisioning",
  };
  db = new pg.Client({
    ...connection,
    user: `postgres.${checkpointProject}`,
    password: config.operatorPassword,
  });
  db.on("error", () => {});
  await db.connect();
  config.operatorPassword = "";
  phase = "restricted-role-and-login";
  const report = await provisionArchiveWorker(db, {
    password: config.workerPassword,
    expiresAt: config.expiresAt,
    checkpoint,
    verifyLogin: async () => {
      const worker = new pg.Client({
        ...connection,
        user: `hisaab_archive_worker.${checkpointProject}`,
        password: config.workerPassword,
        application_name: "hisaab-restricted-archive-login-verification",
      });
      worker.on("error", () => {});
      try {
        await worker.connect();
        await verifyArchiveLogin(worker);
      } finally {
        await worker.end().catch(() => {});
      }
    },
  });
  config.workerPassword = "";
  const reportFile = path.join(
    directory,
    "archive-database-login.receipt.json",
  );
  // A retry updates metadata only, never the candidate secret or role password.
  if (
    await fs.lstat(reportFile).then((s) => s.isSymbolicLink()).catch(
      (error) => {
        if (error.code !== "ENOENT") throw error;
        return false;
      },
    )
  ) throw Error();
  await fs.writeFile(
    reportFile,
    JSON.stringify({ ...report, checkpointSha256: digest(bytes) }, null, 2),
  );
  console.log(JSON.stringify(report));
} catch {
  console.log(
    JSON.stringify({
      status: "archive-database-setup-stopped",
      phase,
      existingCredentialPreserved: true,
      automaticRotationAttempted: false,
    }),
  );
  process.exitCode = 1;
} finally {
  await db?.end().catch(() => {});
}
