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
} from "../../supabase/operations/database_rollout.mjs";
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
  const owner=randomUUID();
  await db.query("INSERT INTO auth.users VALUES($1)", [owner]);
  await db.query("INSERT INTO auth.sessions VALUES($1,$2,'2030-01-01T12:34:56Z')",[randomUUID(),owner]);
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
} finally {
  await db?.end().catch(() => {});
  if (started) await cluster.stop();
  if (
    path.dirname(path.resolve(directory)) !== path.join(root, "runtime") ||
    !path.basename(directory).startsWith("checkpoint-")
  ) throw Error("Unsafe temporary path.");
  await fs.rm(directory, { recursive: true, force: true });
}
