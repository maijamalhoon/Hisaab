import EmbeddedPostgres from "embedded-postgres";
import pg from "pg";
import fs from "node:fs/promises";
import path from "node:path";
import { randomUUID } from "node:crypto";
import { fileURLToPath } from "node:url";
import assert from "node:assert/strict";
import { migrateDevice } from "../../supabase/functions/finance-sync/device_migration.ts";
globalThis.self = globalThis;
await import("../../supabase/functions/finance-sync/engine.js");
const apply = (r) => JSON.parse(globalThis.hisaabApply(JSON.stringify(r)));
const root = path.dirname(fileURLToPath(import.meta.url)),
  directory = path.join(root, "runtime", `device-migration-${randomUUID()}`);
const cluster = new EmbeddedPostgres({
  databaseDir: directory,
  user: "test_admin",
  password: "synthetic-only",
  port: 56449,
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
    port: 56449,
    user: "test_admin",
    password: "synthetic-only",
    database: "postgres",
  });
  await db.connect();
  await db.query(
    `CREATE ROLE anon;CREATE ROLE authenticated;CREATE ROLE service_role BYPASSRLS;
    CREATE SCHEMA auth;CREATE TABLE auth.users(id uuid PRIMARY KEY);
    CREATE TABLE auth.sessions(id uuid PRIMARY KEY,user_id uuid REFERENCES auth.users(id),not_after timestamptz);
    CREATE FUNCTION auth.uid() RETURNS uuid LANGUAGE sql STABLE AS $$ SELECT null::uuid $$;`,
  );
  for (
    const name
      of (await fs.readdir(path.join(root, "../../supabase/migrations")))
        .filter((n) => n.endsWith(".sql")).sort()
  ) {
    await db.query(
      await fs.readFile(
        path.join(root, "../../supabase/migrations", name),
        "utf8",
      ),
    );
  }
  const owner = randomUUID(),
    session = randomUUID(),
    other = randomUUID(),
    otherSession = randomUUID();
  await db.query("INSERT INTO auth.users VALUES($1),($2)", [owner, other]);
  await db.query("INSERT INTO auth.sessions VALUES($1,$2,null),($3,$4,null)", [
    session,
    owner,
    otherSession,
    other,
  ]);
  const signature =
    "public.hisaab_migrate_device(uuid,uuid,text,text,integer,jsonb,jsonb)";
  for (const role of ["anon", "authenticated", "hisaab_archive_worker"]) {
    assert.equal(
      (await db.query(
        "SELECT has_function_privilege($1,$2,'EXECUTE') AS allowed",
        [role, signature],
      )).rows[0].allowed,
      false,
    );
  }
  console.log(
    "PASS client and archive roles cannot submit a migration projection",
  );
  const commands = [{
    op: "original-opening",
    kind: "create_account",
    payload: {
      id: "bank",
      name: "Bank",
      kind: "bank",
      amountMinor: "1000000",
      date: "2026-12-01",
      _currency: "PKR",
      _expected: {},
    },
  }, {
    op: "original-income",
    kind: "income",
    payload: {
      accountId: "bank",
      amountMinor: "50000",
      date: "2026-12-02",
      _currency: "PKR",
      _expected: {},
    },
  }, {
    op: "original-expense",
    kind: "expense",
    payload: {
      accountId: "bank",
      amountMinor: "20000",
      date: "2026-12-02",
      _currency: "PKR",
      _expected: {},
    },
  }];
  const body = {
    action: "migrate",
    batch: "device-migration-" + "a".repeat(64),
    commands,
    epoch: 1,
  };
  async function rpc(name, a) {
    const query = name === "hisaab_migrate_device"
      ? [
        "SELECT public.hisaab_migrate_device($1,$2,$3,$4,$5,$6,$7) AS result",
        [
          a.p_owner,
          a.p_session,
          a.p_batch,
          a.p_hash,
          a.p_epoch,
          a.p_state == null ? null : JSON.stringify(a.p_state),
          a.p_receipts == null ? null : JSON.stringify(a.p_receipts),
        ],
      ]
      : ["SELECT public.hisaab_service_sync_read($1,$2) AS result", [
        a.p_owner,
        a.p_session,
      ]];
    try {
      await db.query("SET ROLE service_role");
      return { data: (await db.query(...query)).rows[0].result, error: null };
    } catch (error) {
      return { data: null, error: { code: error.code } };
    } finally {
      await db.query("RESET ROLE");
    }
  }
  assert.equal(
    (await migrateDevice(
      { ...body, preview: true },
      owner,
      session,
      rpc,
      apply,
    )).status,
    "ready",
  );
  assert.equal(
    (await db.query("SELECT count(*)::int AS n FROM hisaab.sync_receipts"))
      .rows[0].n,
    0,
  );
  const first = await migrateDevice(body, owner, session, rpc, apply);
  assert.equal(first.status, "accepted");
  assert.equal(first.state.accounts[0].balance, "1030000");
  assert.equal(first.cursor, "3");
  assert.equal(
    (await db.query("SELECT count(*)::int AS n FROM hisaab.sync_receipts"))
      .rows[0].n,
    4,
  );
  assert.equal(
    (await migrateDevice(body, owner, session, rpc, apply)).cursor,
    "3",
  );
  const changed = structuredClone(body);
  changed.commands[1].payload.amountMinor = "100";
  await assert.rejects(migrateDevice(changed, owner, session, rpc, apply));
  console.log(
    "PASS preview writes no money; atomic receipt replay and lost acknowledgements never duplicate it",
  );
  const invalid = structuredClone(body);
  invalid.batch = "device-migration-" + "b".repeat(64);
  invalid.commands[2].payload.amountMinor = "not-money";
  assert.equal(
    (await migrateDevice(invalid, other, otherSession, rpc, apply)).status,
    "review",
  );
  assert.equal(
    (await db.query(
      "SELECT cursor::text,state FROM hisaab.sync_spaces WHERE owner_id=$1",
      [other],
    )).rows[0].state,
    null,
  );
  assert.equal(
    (await db.query(
      "SELECT count(*)::int AS n FROM hisaab.sync_receipts WHERE owner_id=$1",
      [other],
    )).rows[0].n,
    0,
  );
  const overflow = structuredClone(invalid);
  overflow.commands[0].payload.amountMinor = "9223372036854775807";
  overflow.commands[1].payload.amountMinor = "1";
  overflow.commands[2].payload.amountMinor = "1";
  assert.equal(
    (await migrateDevice(overflow, other, otherSession, rpc, apply)).status,
    "review",
  );
  await assert.rejects(migrateDevice(body, other, session, rpc, apply));
  console.log(
    "PASS invalid final commands, intermediate int64 overflow and cross-owner sessions leave no partial money",
  );
  const raced = { ...body, batch: "device-migration-" + "c".repeat(64) };
  let staged = false;
  const raceRpc = async (name, args) => {
    const result = await rpc(name, args);
    if (
      !staged && name === "hisaab_migrate_device" &&
      result.data?.status === "ready"
    ) {
      staged = true;
      await db.query(
        "UPDATE hisaab.sync_spaces SET cursor=1,state=$1 WHERE owner_id=$2",
        [apply({ commands: [commands[0]] }).state, other],
      );
    }
    return result;
  };
  assert.equal(
    (await migrateDevice(raced, other, otherSession, raceRpc, apply)).status,
    "target_not_empty",
  );
  assert.equal(
    (await db.query(
      "SELECT cursor::text FROM hisaab.sync_spaces WHERE owner_id=$1",
      [other],
    )).rows[0].cursor,
    "1",
  );
  assert.equal(
    (await db.query(
      "SELECT count(*)::int AS n FROM hisaab.sync_receipts WHERE owner_id=$1",
      [other],
    )).rows[0].n,
    0,
  );
  console.log(
    "PASS a concurrent account edit wins the empty-target check without a partial import",
  );
} finally {
  await db?.end().catch(() => {});
  if (started) await cluster.stop();
  if (
    path.dirname(path.resolve(directory)) !== path.join(root, "runtime") ||
    !path.basename(directory).startsWith("device-migration-")
  ) throw Error("Unsafe test cleanup target.");
  await fs.rm(directory, { recursive: true, force: true });
}
