// Operator rollback copy, deliberately separate from canonical service archives.
import {
  createCipheriv,
  createDecipheriv,
  createHash,
  randomBytes,
} from "node:crypto";
import { spawn } from "node:child_process";
import path from "node:path";

export const checkpointProject = "dbabgqndqrfsjusljmmo";
export const checkpointVersions = [
  "20261201105901",
  "20261201105904",
  "20261201110104",
];
export const canonicalCheckpointVersions = [
  ...checkpointVersions,
  "20261202062302",
  "20261202114456",
];
export const archiveCheckpointVersions = [
  ...canonicalCheckpointVersions,
  "20261203114728",
];
export const deviceCheckpointVersions = [
  ...archiveCheckpointVersions,
  "20261203124320",
];
export const wireCheckpointVersions = [
  ...deviceCheckpointVersions,
  "20261203135220",
];
export function checkpointStage(versions) {
  return [
    checkpointVersions,
    canonicalCheckpointVersions,
    archiveCheckpointVersions,
    deviceCheckpointVersions,
    wireCheckpointVersions,
  ].findIndex(
    (expected) => JSON.stringify(versions) === JSON.stringify(expected),
  );
}
const format = "hisaab-database-checkpoint-v1";
const aad = Buffer.from(`${format}:${checkpointProject}`);
export const digest = (value) =>
  createHash("sha256").update(value).digest("hex");
const invalid = () => {
  throw Error("Database checkpoint validation failed.");
};
const quote = (name) => '"' + name.replaceAll('"', '""') + '"';

export function sealCheckpoint(payload, key) {
  if (
    !/^[a-f0-9]{64}$/.test(key ?? "") ||
    payload?.projectId !== checkpointProject
  ) invalid();
  const iv = randomBytes(12),
    cipher = createCipheriv("aes-256-gcm", Buffer.from(key, "hex"), iv);
  cipher.setAAD(aad);
  const plain = Buffer.from(JSON.stringify(payload));
  try {
    const ciphertext = Buffer.concat([cipher.update(plain), cipher.final()]);
    return Buffer.from(
      JSON.stringify({
        format,
        projectId: checkpointProject,
        iv: iv.toString("hex"),
        tag: cipher.getAuthTag().toString("hex"),
        ciphertext: ciphertext.toString("base64"),
      }),
    );
  } finally {
    plain.fill(0);
  }
}

export function openCheckpoint(bytes, key) {
  if (!/^[a-f0-9]{64}$/.test(key ?? "") || bytes.length > 96 * 1024 * 1024) {
    invalid();
  }
  const envelope = JSON.parse(bytes.toString());
  if (
    envelope.format !== format || envelope.projectId !== checkpointProject ||
    !/^[a-f0-9]{24}$/.test(envelope.iv ?? "") ||
    !/^[a-f0-9]{32}$/.test(envelope.tag ?? "") ||
    typeof envelope.ciphertext !== "string" ||
    !/^[A-Za-z0-9+/]+={0,2}$/.test(envelope.ciphertext)
  ) invalid();
  const cipher = createDecipheriv(
    "aes-256-gcm",
    Buffer.from(key, "hex"),
    Buffer.from(envelope.iv, "hex"),
  );
  cipher.setAAD(aad);
  cipher.setAuthTag(Buffer.from(envelope.tag, "hex"));
  const plain = Buffer.concat([
    cipher.update(Buffer.from(envelope.ciphertext, "base64")),
    cipher.final(),
  ]);
  try {
    const result = JSON.parse(plain.toString());
    if (
      result.projectId !== checkpointProject || result.format !== format ||
      !Number.isFinite(Date.parse(result.capturedAt)) ||
      Date.parse(result.capturedAt) > Date.now() + 60000 ||
      checkpointStage(result.inventory?.migrations?.map((row) => row.version)) <
        0 ||
      (checkpointStage(
            result.inventory?.migrations?.map((row) => row.version),
          ) >= 3 &&
        !/^[a-f0-9]{64}$/.test(result.inventory?.triggersSha256 ?? "")) ||
      typeof result.dump !== "string" ||
      digest(Buffer.from(result.dump, "base64")) !== result.dumpSha256
    ) invalid();
    return result;
  } finally {
    plain.fill(0);
  }
}

// Neither passwords nor provider error text enter command arguments or reports.
// The native PostgreSQL tools receive only their own private PG environment.
export function toolEnvironment(connection, caPath) {
  const env = {};
  for (
    const name of [
      "PATH",
      "Path",
      "SystemRoot",
      "WINDIR",
      "TEMP",
      "TMP",
      "HOME",
      "LANG",
    ]
  ) {
    if (process.env[name]) env[name] = process.env[name];
  }
  Object.assign(env, {
    PGHOST: connection.host,
    PGPORT: String(connection.port),
    PGUSER: connection.user,
    PGPASSWORD: connection.password,
    PGDATABASE: "postgres",
    PGCONNECT_TIMEOUT: "15",
    PGAPPNAME: "hisaab-database-checkpoint",
    PGSSLMODE: caPath ? "verify-full" : "disable",
    PGOPTIONS: "-c statement_timeout=60000 -c lock_timeout=10000",
  });
  if (caPath) env.PGSSLROOTCERT = caPath;
  else if (connection.host !== "127.0.0.1") invalid();
  return env;
}

export async function runTool(
  executable,
  args,
  { env, input, timeout = 90000, maximum = 64 * 1024 * 1024 } = {},
) {
  return await new Promise((resolve, reject) => {
    const child = spawn(executable, args, {
      env,
      windowsHide: true,
      stdio: ["pipe", "pipe", "pipe"],
    });
    const chunks = [];
    let size = 0, failed = false, errors = 0, diagnostic = "";
    const stop = () => {
      failed = true;
      child.kill();
    };
    const timer = setTimeout(stop, timeout);
    child.stdout.on("data", (chunk) => {
      size += chunk.length;
      if (size > maximum) stop();
      else chunks.push(chunk);
    });
    child.stderr.on("data", (chunk) => {
      errors += chunk.length;
      if (errors > 65536) stop();
      else diagnostic += chunk.toString();
    });
    child.on("error", () => {
      clearTimeout(timer);
      reject(Error("PostgreSQL tool failed."));
    });
    child.stdin.on("error", () => {
      failed = true;
    });
    child.on("close", (code) => {
      clearTimeout(timer);
      if (failed || code !== 0 || errors > 0) {
        const category = /already exists/.test(diagnostic)
          ? "existing-local-object"
          : /role .+ does not exist/.test(diagnostic)
          ? "missing-local-role"
          : /function .+ does not exist|type .+ does not exist|schema .+ does not exist/
              .test(diagnostic)
          ? "missing-local-dependency"
          : /permission denied/.test(diagnostic)
          ? "permission-denied"
          : /certificate|SSL/.test(diagnostic)
          ? "tls"
          : "tool-failed";
        const statementKind = /Command was: ([A-Z]+(?: [A-Z]+)?)/.exec(
          diagnostic,
        )?.[1];
        reject(
          Object.assign(Error("PostgreSQL tool failed."), {
            category,
            statementKind: [
                "CREATE SCHEMA",
                "CREATE EXTENSION",
                "CREATE FUNCTION",
                "CREATE TABLE",
                "ALTER TABLE",
                "ALTER DEFAULT",
                "COPY",
                "GRANT",
                "REVOKE",
                "COMMENT ON",
                "SET",
              ].includes(statementKind)
              ? statementKind
              : "other",
          }),
        );
      } else resolve(Buffer.concat(chunks));
    });
    child.stdin.end(input);
  });
}

export async function databaseInventory(db, { includeTriggers = false } = {}) {
  // Row JSON must be independent of the operator machine's time zone.
  await db.query("SET TIME ZONE 'UTC'");
  const migrations = (await db.query(
    "SELECT version,name FROM supabase_migrations.schema_migrations ORDER BY version",
  )).rows;
  const tables = (await db.query(
    "SELECT schemaname,tablename FROM pg_tables WHERE schemaname IN ('hisaab','public','auth','supabase_migrations') ORDER BY schemaname,tablename",
  )).rows;
  const rows = [];
  for (const { schemaname, tablename } of tables) {
    const result = (await db.query(
      `SELECT count(*)::text AS count, md5(coalesce(string_agg(to_jsonb(t)::text,E'\\n' ORDER BY to_jsonb(t)::text),'')) AS digest FROM ${
        quote(schemaname)
      }.${quote(tablename)} t`,
    )).rows[0];
    rows.push({ schema: schemaname, table: tablename, ...result });
  }
  // Ownership changes during isolated restore; compare client grants, definitions,
  // policies, constraints and RLS, excluding only implicit owner privileges.
  const catalog = (await db.query(`
    SELECT jsonb_build_object(
      'relations',(SELECT jsonb_agg(x ORDER BY x::text) FROM (
        SELECT c.relname,c.relkind,c.relrowsecurity,c.relforcerowsecurity,
          (SELECT jsonb_agg(jsonb_build_array(a.attname,format_type(a.atttypid,a.atttypmod),a.attnotnull,
            pg_get_expr(d.adbin,d.adrelid)) ORDER BY a.attnum)
           FROM pg_attribute a LEFT JOIN pg_attrdef d ON d.adrelid=a.attrelid AND d.adnum=a.attnum
           WHERE a.attrelid=c.oid AND a.attnum>0 AND NOT a.attisdropped) AS columns
        FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
        WHERE n.nspname='hisaab' AND c.relkind IN ('r','p','v')) x),
      'functions',(SELECT jsonb_agg(pg_get_functiondef(p.oid) ORDER BY p.oid::regprocedure::text)
        FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='hisaab'),
      'constraints',(SELECT jsonb_agg(jsonb_build_array(c.conname,pg_get_constraintdef(c.oid)) ORDER BY c.conname)
        FROM pg_constraint c JOIN pg_namespace n ON n.oid=c.connamespace WHERE n.nspname='hisaab'),
      'indexes',(SELECT jsonb_agg(jsonb_build_array(indexname,indexdef) ORDER BY indexname)
        FROM pg_indexes WHERE schemaname='hisaab'),
      'policies',(SELECT jsonb_agg(to_jsonb(p) ORDER BY p.tablename,p.policyname) FROM pg_policies p WHERE schemaname='hisaab'),
      'tableGrants',(SELECT jsonb_agg(x ORDER BY x::text) FROM (
        SELECT c.relname,CASE a.grantee WHEN 0 THEN 'PUBLIC' ELSE pg_get_userbyid(a.grantee) END AS grantee,
          a.privilege_type,a.is_grantable
        FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace,
          LATERAL aclexplode(coalesce(c.relacl,acldefault('r',c.relowner))) a
        WHERE n.nspname='hisaab' AND c.relkind IN ('r','p') AND a.grantee<>c.relowner) x),
      'columnGrants',(SELECT jsonb_agg(x ORDER BY x::text) FROM (
        SELECT c.relname,att.attname,CASE a.grantee WHEN 0 THEN 'PUBLIC' ELSE pg_get_userbyid(a.grantee) END AS grantee,
          a.privilege_type,a.is_grantable
        FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
        JOIN pg_attribute att ON att.attrelid=c.oid, LATERAL aclexplode(att.attacl) a
        WHERE n.nspname='hisaab' AND a.grantee<>c.relowner) x),
      'functionGrants',(SELECT jsonb_agg(x ORDER BY x::text) FROM (
        SELECT p.oid::regprocedure::text AS signature,
          CASE a.grantee WHEN 0 THEN 'PUBLIC' ELSE pg_get_userbyid(a.grantee) END AS grantee,
          a.privilege_type,a.is_grantable
        FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace,
          LATERAL aclexplode(coalesce(p.proacl,acldefault('f',p.proowner))) a
        WHERE n.nspname='hisaab' AND a.grantee<>p.proowner) x)
    )::text AS catalog`)).rows[0].catalog;
  const result = {
    migrations,
    rows,
    catalogSha256: digest(catalog),
    catalogSections: Object.fromEntries(
      Object.entries(JSON.parse(catalog)).map((
        [name, value],
      ) => [name, digest(JSON.stringify(value))]),
    ),
  };
  if (includeTriggers) {
    const triggers = (await db.query(
      "SELECT coalesce(jsonb_agg(pg_get_triggerdef(t.oid) ORDER BY c.relname,t.tgname),'[]'::jsonb)::text AS definitions FROM pg_trigger t JOIN pg_class c ON c.oid=t.tgrelid JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='hisaab' AND NOT t.tgisinternal",
    )).rows[0].definitions;
    result.triggersSha256 = digest(triggers);
  }
  return result;
}

export async function captureDatabaseCheckpoint(
  db,
  connection,
  toolsDirectory,
  caPath,
) {
  const capturedAt = new Date().toISOString();
  await db.query("BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY");
  try {
    const inventory = await databaseInventory(db, { includeTriggers: true });
    const stage = checkpointStage(
      inventory.migrations.map((row) => row.version),
    );
    if (
      stage < 0 ||
      inventory.rows.filter((r) => ["public", "hisaab"].includes(r.schema))
          .length !== (stage === 0 ? 13 : stage === 4 ? 16 : 15) ||
      inventory.rows.filter((r) => ["public", "hisaab"].includes(r.schema))
        .some((r) => r.count !== "0")
    ) invalid();
    const roles = (await db.query(
      "SELECT rolname FROM pg_roles WHERE rolname !~ '^pg_' ORDER BY rolname",
    )).rows.map((r) => r.rolname);
    const snapshot =
      (await db.query("SELECT pg_export_snapshot() AS id")).rows[0].id;
    if (!/^[0-9A-F-]+$/.test(snapshot)) invalid();
    const env = toolEnvironment(connection, caPath);
    env.PGOPTIONS += " -c default_transaction_read_only=on";
    const dump = await runTool(
      path.join(
        toolsDirectory,
        process.platform === "win32" ? "pg_dump.exe" : "pg_dump",
      ),
      [
        "--format=custom",
        "--no-password",
        "--lock-wait-timeout=10000",
        `--snapshot=${snapshot}`,
        "--schema=hisaab",
        "--schema=public",
        "--schema=auth",
        "--schema=supabase_migrations",
      ],
      { env },
    );
    if (dump.subarray(0, 5).toString() !== "PGDMP") invalid();
    const payload = {
      format,
      projectId: checkpointProject,
      capturedAt,
      inventory,
      roles,
      dumpSha256: digest(dump),
      dump: dump.toString("base64"),
    };
    dump.fill(0);
    await db.query("COMMIT");
    return payload;
  } catch (error) {
    await db.query("ROLLBACK").catch(() => {});
    throw error;
  }
}
