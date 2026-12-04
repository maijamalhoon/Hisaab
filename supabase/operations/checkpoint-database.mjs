import pg from "pg";
import fs from "node:fs/promises";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { randomUUID } from "node:crypto";
import { databaseTls } from "./database_tls.mjs";
import {
  captureDatabaseCheckpoint,
  checkpointProject,
  digest,
  openCheckpoint,
  runTool,
  sealCheckpoint,
} from "./database_checkpoint.mjs";
import {
  deployReviewedMigrations,
  reviewedMigrationPlan,
} from "./database_rollout.mjs";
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
    typeof config.password !== "string" || !config.password.length ||
    config.password.length > 4096 || !/^[a-f0-9]{64}$/.test(config.key ?? "") ||
    path.resolve(config.directory) !== directory ||
    !path.isAbsolute(config.postgresBin)
  ) throw Error();
  const connection = {
    host: "aws-0-ap-northeast-2.pooler.supabase.com",
    port: 5432,
    user: `postgres.${checkpointProject}`,
    database: "postgres",
    password: config.password,
  };
  let payload, archive, readback;
  if (config.archiveFile) {
    phase = "encrypted-copy";
    archive = path.resolve(config.archiveFile);
    if (
      path.dirname(archive) !== directory ||
      !/^database-checkpoint-[a-f0-9-]{36}\.hisaab-database$/.test(
        path.basename(archive),
      ) ||
      (await fs.lstat(archive)).isSymbolicLink()
    ) throw Error();
    readback = await fs.readFile(archive);
    payload = openCheckpoint(readback, config.key);
  } else {
    if (config.deployReviewed) throw Error();
    phase = "connection";
    const caPath = fileURLToPath(
      new URL("./certificates/supabase-prod-ca-2021.crt", import.meta.url),
    );
    db = new pg.Client({
      ...connection,
      ssl: databaseTls(),
      connectionTimeoutMillis: 15000,
      query_timeout: 75000,
      statement_timeout: 60000,
      application_name: "hisaab-rollback-copy-readonly",
    });
    db.on("error", () => {});
    await db.connect();
    phase = "capture";
    payload = await captureDatabaseCheckpoint(
      db,
      connection,
      config.postgresBin,
      caPath,
    );
    await db.end();
    db = null;
    config.password = "";
    connection.password = "";
    phase = "encrypted-copy";
    const id = randomUUID();
    archive = path.join(directory, `database-checkpoint-${id}.hisaab-database`);
    const sealed = sealCheckpoint(payload, config.key);
    const file = await fs.open(archive, "wx", 0o600);
    try {
      await file.writeFile(sealed);
      await file.sync();
    } finally {
      await file.close();
    }
    readback = await fs.readFile(archive);
    const verified = openCheckpoint(readback, config.key);
    if (
      verified.dumpSha256 !== payload.dumpSha256 ||
      digest(readback) !== digest(sealed)
    ) throw Error();
    verified.dump = "";
  }
  if (config.deployReviewed) {
    phase = "reviewed-migration";
    const receiptPath = archive.replace(".hisaab-database", ".receipt.json");
    if ((await fs.lstat(receiptPath)).isSymbolicLink()) throw Error();
    const receipt = JSON.parse(await fs.readFile(receiptPath, "utf8"));
    const plan = await reviewedMigrationPlan(
      payload.inventory.migrations.map((row) => row.version),
    );
    if (
      receipt.status !== "verified-database-checkpoint" ||
      receipt.projectId !== checkpointProject ||
      receipt.archiveSha256 !== digest(readback) ||
      receipt.capturedAt !== payload.capturedAt ||
      receipt.rehearsal?.archiveSha256 !== digest(readback) ||
      ![
        "allTableDigestsMatch",
        "applicationCatalogAndGrantsMatch",
        "pendingMigrationsAppliedLocally",
        "clientFinancialAccessDenied",
        "transactionRollbackMatches",
        "temporaryClusterRemoved",
      ]
        .every((name) => receipt.rehearsal[name] === true) ||
      JSON.stringify(receipt.rehearsal.migrations) !==
        JSON.stringify(
          plan.map((row) => ({ name: row.filename, sha256: row.sha256 })),
        )
    ) throw Error();
    db = new pg.Client({
      ...connection,
      ssl: databaseTls(),
      connectionTimeoutMillis: 15000,
      query_timeout: 30000,
      application_name: "hisaab-reviewed-canonical-rollout",
    });
    db.on("error", () => {});
    await db.connect();
    const result = await deployReviewedMigrations(db, payload, plan);
    await db.end();
    db = null;
    const report = {
      status: "verified-database-rollout",
      projectId: checkpointProject,
      checkedAt: new Date().toISOString(),
      checkpointArchive: path.basename(archive),
      checkpointSha256: digest(readback),
      ...result,
      edgeDeploymentChanged: false,
      runtimeCredentialConfigured: false,
      appReadinessChanged: false,
    };
    const record = await fs.open(
      path.join(directory, `database-rollout-${randomUUID()}.receipt.json`),
      "wx",
      0o600,
    );
    try {
      await record.writeFile(JSON.stringify(report, null, 2));
      await record.sync();
    } finally {
      await record.close();
    }
    console.log(JSON.stringify(report));
  } else {
    phase = "rehearsal";
    const target = fileURLToPath(
      new URL(
        "../../experiments/backend/rehearse-database.mjs",
        import.meta.url,
      ),
    );
    const result = JSON.parse((await runTool(process.execPath, [target], {
      env: Object.fromEntries(
        Object.entries(process.env).filter(([key]) =>
          !["NODE_DEBUG", "NODE_OPTIONS"].includes(key)
        ),
      ),
      input: JSON.stringify({
        archive,
        key: config.key,
        postgresBin: config.postgresBin,
      }),
      timeout: 90000,
      maximum: 65536,
    })).toString());
    if (
      result.status !== "verified-local-database-rollback" ||
      result.archiveSha256 !== digest(readback)
    ) throw Error();
    config.key = "";
    payload.dump = "";
    phase = "receipt";
    const report = {
      status: "verified-database-checkpoint",
      projectId: checkpointProject,
      capturedAt: payload.capturedAt,
      archive: path.basename(archive),
      archiveSha256: digest(readback),
      bytes: readback.length,
      expiresAt: new Date(Date.parse(payload.capturedAt) + 29 * 86400000)
        .toISOString(),
      readOnlyHosted: true,
      hostedChanges: false,
      independentEscrow: false,
      authUsers: payload.inventory.rows.find((r) =>
        r.schema === "auth" && r.table === "users"
      )?.count,
      authSessions: payload.inventory.rows.find((r) =>
        r.schema === "auth" && r.table === "sessions"
      )?.count,
      applicationTables: payload.inventory.rows.filter((r) =>
        ["hisaab", "public"].includes(r.schema)
      ).length,
      migrations: payload.inventory.migrations,
      rehearsal: result,
    };
    const receipt = await fs.open(
      archive.replace(".hisaab-database", ".receipt.json"),
      "wx",
      0o600,
    );
    try {
      await receipt.writeFile(JSON.stringify(report, null, 2));
      await receipt.sync();
    } finally {
      await receipt.close();
    }
    console.log(JSON.stringify(report));
  }
} catch {
  console.log(JSON.stringify({ status: "database-checkpoint-failed", phase }));
  process.exitCode = 1;
} finally {
  await db?.end().catch(() => {});
}
