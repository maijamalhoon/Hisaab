import pg from "pg";
import { databaseFailure, databaseTls } from "./database_tls.mjs";
let db, phase = "input";
try {
  let input = "";
  for await (const chunk of process.stdin) {
    input += chunk;
    if (Buffer.byteLength(input) > 8192) throw Error();
  }
  const config = JSON.parse(input);
  input = "";
  if (
    config.projectId !== "dbabgqndqrfsjusljmmo" ||
    typeof config.password !== "string" || !config.password.length ||
    config.password.length > 4096
  ) throw Error();
  phase = "TLS configuration";
  const ssl = databaseTls();
  phase = "TLS connection";
  db = new pg.Client({
    host: "aws-0-ap-northeast-2.pooler.supabase.com",
    port: 5432,
    user: "postgres.dbabgqndqrfsjusljmmo",
    database: "postgres",
    password: config.password,
    ssl,
    connectionTimeoutMillis: 15000,
    query_timeout: 15000,
    statement_timeout: 10000,
    application_name: "hisaab-operator-readonly-preflight",
  });
  db.on("error", () => {});
  await db.connect();
  config.password = "";
  phase = "read-only inventory";
  await db.query("BEGIN READ ONLY");
  const migrations = await db.query(
    "SELECT version,name FROM supabase_migrations.schema_migrations ORDER BY version",
  );
  const expected = ["20261201105901", "20261201105904", "20261201110104"];
  const deployed = [...expected, "20261202062302", "20261202114456"];
  const archive = [...deployed, "20261203114728"];
  const device = [...archive, "20261203124320"];
  if (
    ![expected, deployed, archive, device, [...device, "20261203135220"]].some(
      (versions) =>
        JSON.stringify(migrations.rows.map((row) => row.version)) ===
          JSON.stringify(versions),
    )
  ) {
    throw Object.assign(Error(), { code: "HISAAB_MIGRATION_MISMATCH" });
  }
  const counts = await db.query(
    "SELECT (SELECT count(*)::int FROM auth.users) auth_users, " +
      "(SELECT count(*)::int FROM auth.sessions) auth_sessions, " +
      "(SELECT count(*)::int FROM pg_tables WHERE schemaname IN ('public','hisaab')) application_tables",
  );
  await db.query("COMMIT");
  console.log(
    JSON.stringify({
      status: "verified-database-operator",
      projectId: "dbabgqndqrfsjusljmmo",
      tlsVerified: true,
      readOnly: true,
      migrations: migrations.rows,
      counts: counts.rows[0],
      runtimeCredential: false,
    }),
  );
} catch (error) {
  console.log(JSON.stringify(databaseFailure(error, phase)));
  process.exitCode = 1;
} finally {
  await db?.end().catch(() => {});
}
