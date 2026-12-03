// Restores a protected checkpoint only into a new loopback-only temporary cluster.
// No hosted destination is accepted. Logs/provider data never enter its report.
import EmbeddedPostgres from "embedded-postgres";
import pg from "pg";
import fs from "node:fs/promises";
import path from "node:path";
import { randomBytes, randomUUID } from "node:crypto";
import { fileURLToPath } from "node:url";
import {
  databaseInventory,
  digest,
  openCheckpoint,
  runTool,
  toolEnvironment,
} from "../../supabase/operations/database_checkpoint.mjs";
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
  cluster = new EmbeddedPostgres({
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
          role === "service_role" ? " BYPASSRLS" : ""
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
  const before = await databaseInventory(db);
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
  await db.query("BEGIN");
  for (
    const name of [
      "20261202062302_canonical_command_sync.sql",
      "20261202114456_independent_deletion_journal.sql",
    ]
  ) {
    const sql = await fs.readFile(
      fileURLToPath(
        new URL(`../../supabase/migrations/${name}`, import.meta.url),
      ),
      "utf8",
    );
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
  await db.query("ROLLBACK");
  const after = await databaseInventory(db);
  if (
    JSON.stringify(after) !== JSON.stringify(before) ||
    (await db.query("SELECT to_regclass('hisaab.sync_spaces') AS spaces"))
        .rows[0].spaces !== null
  ) throw Error();
  await db.end();
  db = null;
  await cluster.stop();
  started = false;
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
