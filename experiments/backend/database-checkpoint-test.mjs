import EmbeddedPostgres from "embedded-postgres";
import pg from "pg";
import fs from "node:fs/promises";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { randomUUID } from "node:crypto";
import assert from "node:assert/strict";
import {
  checkpointVersions,
  databaseInventory,
  digest,
} from "../../supabase/operations/database_checkpoint.mjs";
import {
  deployReviewedMigrations,
  reviewedMigrationPlan,
  verifyArchiveWorkerAccess,
} from "../../supabase/operations/database_rollout.mjs";
import {
  provisionArchiveWorker,
  verifyArchiveLogin,
} from "../../supabase/operations/archive_worker_access.mjs";
const root = path.dirname(fileURLToPath(import.meta.url));
const directory = path.join(root, "runtime", `checkpoint-${randomUUID()}`);
const cluster = new EmbeddedPostgres({
  databaseDir: directory,
  user: "test_admin",
  password: "synthetic-only",
  port: 56448,
  persistent: true,
  createPostgresUser: false,
  autoRehydrateSymlinks: true,
  postgresFlags: ["-h", "127.0.0.1"],
  onLog: () => {},
  onError: () => {},
});
let db, started = false;
try {
  await fs.mkdir(directory, { recursive: true });
  await cluster.initialise();
  await fs.writeFile(
    path.join(directory, "pg_hba.conf"),
    "local all all trust\nhost all all 127.0.0.1/32 scram-sha-256\n",
  );
  await cluster.start();
  started = true;
  db = new pg.Client({
    host: "127.0.0.1",
    port: 56448,
    user: "test_admin",
    password: "synthetic-only",
    database: "postgres",
  });
  await db.connect();
  await db.query(
    `CREATE ROLE anon;CREATE ROLE authenticated;CREATE ROLE service_role BYPASSRLS;
    CREATE SCHEMA auth;CREATE TABLE auth.users(id uuid PRIMARY KEY);
    CREATE TABLE auth.sessions(id uuid PRIMARY KEY,user_id uuid REFERENCES auth.users(id),not_after timestamptz);
    CREATE FUNCTION auth.uid() RETURNS uuid LANGUAGE sql STABLE AS $$ SELECT null::uuid $$;
    CREATE SCHEMA supabase_migrations;
    CREATE TABLE supabase_migrations.schema_migrations(version text PRIMARY KEY,name text,statements text[]);`,
  );
  const filenames =
    (await fs.readdir(path.join(root, "../../supabase/migrations"))).filter(
      (name) => checkpointVersions.includes(name.slice(0, 14)),
    ).sort();
  for (const name of filenames) {
    const sql = await fs.readFile(
      path.join(root, "../../supabase/migrations", name),
      "utf8",
    );
    await db.query(sql);
    await db.query(
      "INSERT INTO supabase_migrations.schema_migrations VALUES($1,$2,$3)",
      [name.slice(0, 14), name.slice(15, -4), [sql]],
    );
  }
  const owner = randomUUID();
  await db.query("INSERT INTO auth.users VALUES($1)", [owner]);
  await db.query(
    "INSERT INTO auth.sessions VALUES($1,$2,'2030-01-01T12:34:56Z')",
    [randomUUID(), owner],
  );
  await db.query("SET TIME ZONE 'Asia/Karachi'");
  const checkpoint = {
    capturedAt: new Date().toISOString(),
    inventory: await databaseInventory(db),
  };
  await db.query("SET TIME ZONE 'America/New_York'");
  assert.deepEqual(await databaseInventory(db), checkpoint.inventory);
  console.log("PASS checkpoint inventory is exact across operator time zones");
  const plan = await reviewedMigrationPlan();
  await assert.rejects(
    deployReviewedMigrations(db, {
      ...checkpoint,
      capturedAt: "2000-01-01T00:00:00Z",
    }, plan),
  );
  await assert.rejects(
    deployReviewedMigrations(db, {
      ...checkpoint,
      inventory: { ...checkpoint.inventory, catalogSha256: "changed" },
    }, plan),
  );
  assert.equal(
    (await db.query("SELECT to_regclass('hisaab.sync_spaces') AS t")).rows[0].t,
    null,
  );
  console.log("PASS stale or changed preimage refuses rollout without writes");
  const bad = plan.map((row) => ({ ...row }));
  bad[1].sql += "\nSELECT 1/0;";
  bad[1].sha256 = digest(bad[1].sql);
  await assert.rejects(deployReviewedMigrations(db, checkpoint, bad));
  assert.deepEqual(await databaseInventory(db), checkpoint.inventory);
  console.log(
    "PASS second migration failure rolls back schema, grants and migration history together",
  );
  const result = await deployReviewedMigrations(db, checkpoint, plan);
  assert.equal(result.alreadyApplied, false);
  assert.equal(result.verification.clients_denied, true);
  assert.equal(
    (await deployReviewedMigrations(db, checkpoint, plan)).alreadyApplied,
    true,
  );
  await db.query(
    "UPDATE supabase_migrations.schema_migrations SET statements=ARRAY['changed'] WHERE version=$1",
    [plan[1].version],
  );
  await assert.rejects(deployReviewedMigrations(db, checkpoint, plan));
  console.log(
    "PASS exact rollout denies clients and reconciles lost acknowledgements without replay",
  );
  const workerSql = await fs.readFile(
    new URL(
      "../../supabase/migrations/20261203114728_archive_worker_access.sql",
      import.meta.url,
    ),
    "utf8",
  );
  await db.query("BEGIN");
  await db.query(workerSql);
  await db.query("ROLLBACK");
  assert.equal(
    (await db.query(
      "SELECT count(*)::int AS n FROM pg_roles WHERE rolname='hisaab_archive_worker'",
    )).rows[0].n,
    0,
  );
  await db.query(
    "UPDATE supabase_migrations.schema_migrations SET statements=$1::text[] WHERE version=$2",
    [[plan[1].sql], plan[1].version],
  );
  const workerCheckpoint = {
    capturedAt: new Date().toISOString(),
    inventory: await databaseInventory(db),
  };
  const workerPlan = await reviewedMigrationPlan(
    workerCheckpoint.inventory.migrations.map((row) => row.version),
  );
  const workerRollout = await deployReviewedMigrations(
    db,
    workerCheckpoint,
    workerPlan,
  );
  assert.equal(workerRollout.archiveWorker.noBypassRls, true);
  assert.equal(
    (await deployReviewedMigrations(db, workerCheckpoint, workerPlan))
      .alreadyApplied,
    true,
  );
  const role = (await db.query(
    "SELECT rolcanlogin,rolsuper,rolcreatedb,rolcreaterole,rolinherit,rolreplication,rolbypassrls,rolconnlimit FROM pg_roles WHERE rolname='hisaab_archive_worker'",
  )).rows[0];
  assert.deepEqual(role, {
    rolcanlogin: false,
    rolsuper: false,
    rolcreatedb: false,
    rolcreaterole: false,
    rolinherit: false,
    rolreplication: false,
    rolbypassrls: false,
    rolconnlimit: 2,
  });
  const migrationCheckpoint = {
    capturedAt: new Date().toISOString(),
    inventory: await databaseInventory(db),
  };
  const migrationPlan = await reviewedMigrationPlan(
    migrationCheckpoint.inventory.migrations.map((r) => r.version),
  );
  await db.query("BEGIN");
  await db.query(migrationPlan[0].sql);
  await db.query("ROLLBACK");
  assert.deepEqual(await databaseInventory(db), migrationCheckpoint.inventory);
  assert.equal(
    (await db.query(
      "SELECT to_regprocedure('public.hisaab_migrate_device(uuid,uuid,text,text,integer,jsonb,jsonb)') AS f",
    )).rows[0].f,
    null,
  );
  const migrationRollout = await deployReviewedMigrations(
    db,
    migrationCheckpoint,
    migrationPlan,
  );
  assert.equal(
    migrationRollout.deviceMigration.clients_and_archive_denied,
    true,
  );
  assert.equal(
    (await deployReviewedMigrations(db, migrationCheckpoint, migrationPlan))
      .alreadyApplied,
    true,
  );
  console.log(
    "PASS device migration rollout preserves the restricted role, denies direct clients and reconciles lost acknowledgements",
  );
  const wireCheckpoint = {
    capturedAt: new Date().toISOString(),
    inventory: await databaseInventory(db, { includeTriggers: true }),
  };
  const wirePlan = await reviewedMigrationPlan(
    wireCheckpoint.inventory.migrations.map((row) => row.version),
  );
  const incomplete = structuredClone(wireCheckpoint);
  delete incomplete.inventory.triggersSha256;
  await assert.rejects(deployReviewedMigrations(db, incomplete, wirePlan));
  await db.query("BEGIN");
  await db.query(wirePlan[0].sql);
  await db.query("ROLLBACK");
  assert.deepEqual(
    await databaseInventory(db, { includeTriggers: true }),
    wireCheckpoint.inventory,
  );
  const wireRollout = await deployReviewedMigrations(
    db,
    wireCheckpoint,
    wirePlan,
  );
  assert.equal(wireRollout.wire.cache_triggers_enabled, true);
  assert.equal(wireRollout.wire.owner_deletion_cascades, true);
  assert.equal(wireRollout.verification.tables, 16);
  assert.equal(
    (await deployReviewedMigrations(db, wireCheckpoint, wirePlan))
      .alreadyApplied,
    true,
  );
  await db.query(
    "ALTER TABLE hisaab.sync_spaces DISABLE TRIGGER stamp_wire_projection",
  );
  await assert.rejects(deployReviewedMigrations(db, wireCheckpoint, wirePlan));
  await db.query(
    "ALTER TABLE hisaab.sync_spaces ENABLE TRIGGER stamp_wire_projection",
  );
  console.log(
    "PASS wire rollout requires exact trigger inventory, rolls back all derived state and denies disabled cache triggers",
  );
  const currentCheckpoint = {
    capturedAt: new Date().toISOString(),
    inventory: await databaseInventory(db, { includeTriggers: true }),
  };
  const noPending = await reviewedMigrationPlan(
    currentCheckpoint.inventory.migrations.map((row) => row.version),
  );
  assert.deepEqual(noPending, []);
  await assert.rejects(
    deployReviewedMigrations(db, currentCheckpoint, noPending),
  );
  assert.deepEqual(
    await databaseInventory(db, { includeTriggers: true }),
    currentCheckpoint.inventory,
  );
  console.log(
    "PASS current wire checkpoint has no pending migrations and cannot reapply a completed rollout",
  );
  const workerPassword = "a".repeat(64);
  const workerExpiry = new Date(Date.now() + 86400000).toISOString();
  const workerLogin = async (password = workerPassword) => {
    const client = new pg.Client({
      host: "127.0.0.1",
      port: 56448,
      user: "hisaab_archive_worker",
      password,
      database: "postgres",
    });
    try {
      await client.connect();
      await verifyArchiveLogin(client);
    } finally {
      await client.end();
    }
  };
  const provisionOptions = {
    password: workerPassword,
    expiresAt: workerExpiry,
    checkpoint: { ...currentCheckpoint, projectId: "dbabgqndqrfsjusljmmo" },
    verifyLogin: workerLogin,
  };
  await assert.rejects(
    provisionArchiveWorker(db, {
      ...provisionOptions,
      checkpoint: {
        ...provisionOptions.checkpoint,
        capturedAt: "2000-01-01T00:00:00Z",
      },
    }),
  );
  assert.equal((await verifyArchiveWorkerAccess(db)).noLogin, true);
  assert.equal(
    (await provisionArchiveWorker(db, provisionOptions)).resumed,
    false,
  );
  await assert.rejects(
    workerLogin("b".repeat(64)),
    (error) => error.code === "28P01",
  );
  assert.equal(
    (await provisionArchiveWorker(db, provisionOptions)).resumed,
    true,
  );
  await assert.rejects(
    provisionArchiveWorker(db, {
      ...provisionOptions,
      expiresAt: new Date(Date.now() + 2 * 86400000).toISOString(),
    }),
  );
  await assert.rejects(verifyArchiveWorkerAccess(db));
  assert.equal(
    (await verifyArchiveWorkerAccess(db, { loginEnabled: true })).noLogin,
    false,
  );
  console.log(
    "PASS bounded SCRAM login proves real role authentication/read scope, denies Auth/writes and reconciles retries without rotation",
  );
  await db.query(
    "INSERT INTO hisaab.sync_spaces(owner_id,cursor) VALUES($1,9007199254740993)",
    [owner],
  );
  await db.query("SET ROLE hisaab_archive_worker");
  assert.equal(
    (await db.query("SELECT cursor::text FROM hisaab.sync_spaces")).rows[0]
      .cursor,
    "9007199254740993",
  );
  await db.query("SELECT * FROM hisaab.sync_receipts");
  await db.query("SELECT * FROM hisaab.deletion_register");
  for (
    const sql of [
      "UPDATE hisaab.sync_spaces SET cursor=0",
      "SELECT * FROM auth.users",
      "SELECT * FROM auth.sessions",
      "DROP TABLE hisaab.sync_spaces",
    ]
  ) {
    await assert.rejects(db.query(sql), (error) => error.code === "42501");
  }
  assert.equal(
    (await db.query(
      "SELECT has_function_privilege(current_user,'public.hisaab_finalize_account_deletion(uuid,timestamptz)','EXECUTE') AS allowed",
    )).rows[0].allowed,
    true,
  );
  assert.equal(
    (await db.query(
      "SELECT has_function_privilege(current_user,'public.hisaab_sync_commit(uuid,uuid,text,text,bigint,jsonb,jsonb)','EXECUTE') AS allowed",
    )).rows[0].allowed,
    false,
  );
  await db.query("RESET ROLE");
  await db.query("SET ROLE authenticated");
  await assert.rejects(
    db.query("SELECT * FROM hisaab.sync_spaces"),
    (error) => error.code === "42501",
  );
  await db.query("RESET ROLE");
  console.log(
    "PASS archive worker keeps forced RLS and exact reads while financial writes and Auth access remain denied",
  );
} finally {
  await db?.end().catch(() => {});
  if (started) await cluster.stop();
  if (
    path.dirname(path.resolve(directory)) !== path.join(root, "runtime") ||
    !path.basename(directory).startsWith("checkpoint-")
  ) throw Error("Unsafe temporary path.");
  await fs.rm(directory, { recursive: true, force: true });
}
