// Restores a protected checkpoint only into a new loopback-only temporary cluster.
// No hosted destination is accepted. Logs/provider data never enter its report.
import EmbeddedPostgres from "embedded-postgres";
import pg from "pg";
import fs from "node:fs/promises";
import path from "node:path";
import { randomBytes, randomUUID } from "node:crypto";
import { fileURLToPath } from "node:url";
import {
  checkpointAge,
  open,
  restore,
} from "../../supabase/operations/service_backup.mjs";
import { verifyRestoredService } from "../../supabase/operations/restore_verification.mjs";
import {
  databaseInventory,
  digest,
  openCheckpoint,
  runTool,
  toolEnvironment,
} from "../../supabase/operations/database_checkpoint.mjs";
import {
  reviewedMigrationPlan,
  verifyArchiveWorkerAccess,
  verifyCanonicalDatabase,
  verifyDeviceMigrationAccess,
  verifyWireAccess,
} from "../../supabase/operations/database_rollout.mjs";
let cluster, db, directory, started = false, phase = "input";
const root = path.resolve(
  process.env.LOCALAPPDATA ?? "",
  "Hisaab",
  "Operations",
);
async function removeTemporaryCluster() {
  if (!directory) return;
  if (
    path.dirname(path.resolve(directory)) !== root ||
    !/^database-rehearsal-[a-f0-9-]{36}$/.test(path.basename(directory)) ||
    (await fs.lstat(directory)).isSymbolicLink()
  ) throw Error();
  try {
    await fs.stat(path.join(directory, "postmaster.pid"));
    throw Error("Local server still owns cluster.");
  } catch (error) {
    if (error.code !== "ENOENT") throw error;
  }
  await fs.rm(directory, { recursive: true, force: true });
  directory = null;
}
try {
  let text = "";
  for await (const chunk of process.stdin) {
    text += chunk;
    if (Buffer.byteLength(text) > 16384) throw Error();
  }
  const config = JSON.parse(text);
  text = "";
  const archive = path.resolve(config.archive);
  if (
    path.dirname(archive) !== root ||
    !/^database-checkpoint-[a-f0-9-]{36}\.hisaab-database$/.test(
      path.basename(archive),
    )
  ) throw Error();
  const bytes = await fs.readFile(archive),
    payload = openCheckpoint(bytes, config.key);
  config.key = "";
  directory = path.join(root, `database-rehearsal-${randomUUID()}`);
  await fs.mkdir(directory, { mode: 0o700 });
  const password = randomBytes(32).toString("hex");
  // The package's Windows stop uses force-kill and leaves postmaster.pid behind.
  // Use the verified vendor pg_ctl for an orderly stop of this new cluster only;
  // its exit hook dispatches through this override without private library state.
  cluster = new class extends EmbeddedPostgres {
    async stop() {
      if (!started) return;
      await runTool(
        path.join(
          config.postgresBin,
          process.platform === "win32" ? "pg_ctl.exe" : "pg_ctl",
        ),
        [
          "stop",
          "--pgdata",
          directory,
          "--mode=fast",
          "--wait",
          "--timeout=15",
        ],
        { timeout: 20000 },
      );
      started = false;
    }
  }({
    databaseDir: directory,
    user: "postgres",
    password,
    port: 56447,
    persistent: true,
    createPostgresUser: false,
    autoRehydrateSymlinks: true,
    postgresFlags: ["-h", "127.0.0.1"],
    onLog: () => {},
    onError: () => {},
  });
  phase = "local-start";
  await cluster.initialise();
  await cluster.start();
  started = true;
  const connection = {
    host: "127.0.0.1",
    port: 56447,
    user: "postgres",
    database: "postgres",
    password,
  };
  db = new pg.Client({ ...connection, query_timeout: 30000 });
  db.on("error", () => {});
  await db.connect();
  await db.query("SET TIME ZONE 'UTC'");
  for (const role of payload.roles) {
    if (!/^[a-zA-Z_][a-zA-Z0-9_-]{0,62}$/.test(role)) throw Error();
    if (role !== "postgres") {
      await db.query(
        `CREATE ROLE "${role}" NOLOGIN${
          role === "service_role"
            ? " BYPASSRLS"
            : role === "hisaab_archive_worker"
            ? " NOINHERIT NOBYPASSRLS CONNECTION LIMIT 2"
            : ""
        }`,
      );
    }
  }
  await db.query("CREATE SCHEMA extensions");
  // pg_dump includes public's CREATE SCHEMA. This fresh local schema must be
  // empty; omit CASCADE so an unexpected object blocks rather than disappears.
  await db.query("DROP SCHEMA public");
  phase = "local-restore";
  const dump = Buffer.from(payload.dump, "base64");
  payload.dump = "";
  try {
    await runTool(
      path.join(
        config.postgresBin,
        process.platform === "win32" ? "pg_restore.exe" : "pg_restore",
      ),
      [
        "--no-password",
        "--no-owner",
        "--single-transaction",
        "--exit-on-error",
        "--dbname=postgres",
      ],
      { env: toolEnvironment(connection), input: dump },
    );
  } finally {
    dump.fill(0);
  }
  phase = "restored-inventory";
  const inventoryOptions = {
    includeTriggers: payload.inventory.triggersSha256 !== undefined,
  };
  const before = await databaseInventory(db, inventoryOptions);
  if (JSON.stringify(before) !== JSON.stringify(payload.inventory)) {
    const mismatch = {
      migrations: JSON.stringify(before.migrations) !==
        JSON.stringify(payload.inventory.migrations),
      catalog: before.catalogSha256 !== payload.inventory.catalogSha256,
      catalogSections: Object.keys(before.catalogSections).filter((name) =>
        before.catalogSections[name] !==
          payload.inventory.catalogSections?.[name]
      ),
      tables: before.rows.filter((row) =>
        !payload.inventory.rows.some((saved) =>
          JSON.stringify(row) === JSON.stringify(saved)
        )
      )
        .map((row) => ({ schema: row.schema, table: row.table })),
    };
    await fs.writeFile(
      path.join(root, "database-rehearsal-mismatch.json"),
      JSON.stringify(mismatch),
    );
    throw Error();
  }
  phase = "migration-rollback";
  const migrations = [];
  const pending = await reviewedMigrationPlan(
    payload.inventory.migrations.map((row) => row.version),
  );
  await db.query("BEGIN");
  for (const { filename: name, sql } of pending) {
    await db.query(sql);
    migrations.push({ name, sha256: digest(sql) });
  }
  const grants = (await db.query(`SELECT
    has_table_privilege('authenticated','hisaab.sync_spaces','SELECT,INSERT,UPDATE,DELETE') OR
    has_table_privilege('anon','hisaab.sync_spaces','SELECT,INSERT,UPDATE,DELETE') AS direct,
    has_function_privilege('authenticated','public.hisaab_service_sync_read(uuid,uuid,bigint,integer)','EXECUTE') AS client,
    has_function_privilege('service_role','public.hisaab_service_sync_read(uuid,uuid,bigint,integer)','EXECUTE') AS server`))
    .rows[0];
  if (grants.direct || grants.client || !grants.server) throw Error();
  if (pending.length === 1) await verifyArchiveWorkerAccess(db);
  if (pending[0]?.version === "20261203124320") {
    await verifyDeviceMigrationAccess(db);
  }
  if (pending[0]?.version === "20261203135220") await verifyWireAccess(db);
  if (!pending.length) {
    await verifyCanonicalDatabase(db);
    await verifyArchiveWorkerAccess(db);
    await verifyDeviceMigrationAccess(db);
    await verifyWireAccess(db);
  }
  await db.query("ROLLBACK");
  const after = await databaseInventory(db, inventoryOptions);
  phase = "rollback-inventory";
  if (
    JSON.stringify(after) !== JSON.stringify(before) ||
    (pending.length === 2 &&
      (await db.query("SELECT to_regclass('hisaab.sync_spaces') AS spaces"))
          .rows[0].spaces !== null) ||
    (await db.query(
        "SELECT count(*)::int AS n FROM pg_roles WHERE rolname='hisaab_archive_worker'",
      )).rows[0].n !== (payload.roles.includes("hisaab_archive_worker") ? 1 : 0)
  ) throw Object.assign(Error(), { failedChecks: ["rollback-inventory"] });
  let serviceRecovery;
  if (config.serviceRecovery) {
    phase = "service-recovery";
    const input = config.serviceRecovery;
    if (
      !/^[a-f0-9]{64}$/.test(input.key ?? "") ||
      !Number.isInteger(input.restoreEpoch) || input.restoreEpoch < 2
    ) throw Error();
    const readService = async (file, journal = false) => {
      const target = path.resolve(file);
      const pattern = journal
        ? /^service-rehearsal-[a-f0-9-]{36}-revocations\.hisaab-service$/
        : /^service-rehearsal-[a-f0-9-]{36}\.hisaab-service$/;
      if (
        path.dirname(target) !== root || !pattern.test(path.basename(target)) ||
        (await fs.lstat(target)).isSymbolicLink()
      ) throw Error();
      return open(await fs.readFile(target), input.key);
    };
    const snapshot = await readService(input.archive),
      journal = await readService(input.journal, true);
    if (checkpointAge(snapshot) > 3600000 || checkpointAge(journal) > 3600000) {
      throw Error();
    }
    const existing =
      (await db.query("SELECT * FROM hisaab.deletion_register")).rows;
    const blocked = new Set(
      [...snapshot.revocations, ...journal.revocations].map((r) => r.owner_id),
    );
    if (existing.some((r) => !blocked.has(r.owner_id))) throw Error();
    // This is the newly restored loopback-only rehearsal cluster. Identity
    // records may be restored; sessions are explicitly discarded before use.
    await db.query("DELETE FROM auth.sessions");
    await restore(db, snapshot, {
      currentRevocations: journal.revocations,
      restoreEpoch: input.restoreEpoch,
    });
    serviceRecovery = await verifyRestoredService(db, snapshot, {
      currentRevocations: journal.revocations,
      restoreEpoch: input.restoreEpoch,
      existingRevocations: existing,
    });
    input.key = "";
  }
  await db.end();
  db = null;
  phase = "local-stop";
  await cluster.stop();
  started = false;
  phase = "local-cleanup";
  await removeTemporaryCluster();
  console.log(
    JSON.stringify({
      status: "verified-local-database-rollback",
      archiveSha256: digest(bytes),
      allTableDigestsMatch: true,
      applicationCatalogAndGrantsMatch: true,
      migrations,
      pendingMigrationsAppliedLocally: true,
      clientFinancialAccessDenied: true,
      transactionRollbackMatches: true,
      temporaryClusterRemoved: true,
      hostedRestore: false,
      platformSettingsIncluded: false,
      ...(serviceRecovery ? { serviceRecovery } : {}),
    }),
  );
} catch (error) {
  const report = {
    status: "database-rehearsal-failed",
    phase,
    category: [
        "missing-local-role",
        "missing-local-dependency",
        "permission-denied",
        "tls",
        "tool-failed",
        "existing-local-object",
      ].includes(error?.category)
      ? error.category
      : "verification-failed",
    statementKind: error?.statementKind ?? null,
    failedChecks: Array.isArray(error?.failedChecks)
      ? error.failedChecks.filter((name) =>
        [
          "isolated",
          "auth_denied",
          "only_recovery_reads",
          "reads_allowed",
          "commit_denied",
          "finalizer_allowed",
          "rollback-inventory",
        ].includes(name)
      )
      : [],
  };
  if (directory) {
    await fs.writeFile(
      path.join(path.dirname(directory), "database-rehearsal.status.json"),
      JSON.stringify(report),
    ).catch(() => {});
  }
  console.log(JSON.stringify(report));
  process.exitCode = 1;
} finally {
  await db?.end().catch(() => {});
  if (started) {
    try {
      await cluster.stop();
      started = false;
    } catch {}
  }
  // A stopped isolated cluster is temporary, including failed restore attempts.
  // If shutdown cannot be confirmed, preserve its named private directory.
  if (!started) await removeTemporaryCluster().catch(() => {});
}
