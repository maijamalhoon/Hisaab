import fs from "node:fs/promises";
import {
  checkpointVersions,
  databaseInventory,
  digest,
} from "./database_checkpoint.mjs";

export async function reviewedMigrationPlan() {
  const result = [];
  for (
    const filename of [
      "20261202062302_canonical_command_sync.sql",
      "20261202114456_independent_deletion_journal.sql",
    ]
  ) {
    const sql = await fs.readFile(
      new URL(`../migrations/${filename}`, import.meta.url),
      "utf8",
    );
    result.push({
      filename,
      version: filename.slice(0, 14),
      name: filename.slice(15, -4),
      sql,
      sha256: digest(sql),
    });
  }
  return result;
}

export async function verifyCanonicalDatabase(db) {
  const result = (await db.query(`SELECT
    (SELECT count(*)::int FROM pg_tables WHERE schemaname='hisaab') AS tables,
    NOT EXISTS(SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
      WHERE n.nspname='hisaab' AND c.relkind IN ('r','p') AND (NOT c.relrowsecurity OR NOT c.relforcerowsecurity)) AS rls,
    NOT EXISTS(SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
      WHERE n.nspname='hisaab' AND c.relkind IN ('r','p') AND
        (has_any_column_privilege('anon',c.oid,'SELECT,INSERT,UPDATE,REFERENCES') OR
         has_any_column_privilege('authenticated',c.oid,'SELECT,INSERT,UPDATE,REFERENCES') OR
         has_table_privilege('anon',c.oid,'DELETE,TRUNCATE,TRIGGER') OR
         has_table_privilege('authenticated',c.oid,'DELETE,TRUNCATE,TRIGGER'))) AS clients_denied,
    NOT has_function_privilege('authenticated','hisaab.actor()','EXECUTE') AS legacy_actor_denied,
    NOT has_function_privilege('authenticated','public.hisaab_sync_read(bigint,integer)','EXECUTE') AS legacy_read_denied,
    NOT has_function_privilege('authenticated','public.hisaab_delete_account()','EXECUTE') AS legacy_delete_denied,
    NOT has_function_privilege('anon','public.hisaab_sync_commit(uuid,uuid,text,text,bigint,jsonb,jsonb)','EXECUTE') AND
    NOT has_function_privilege('authenticated','public.hisaab_sync_commit(uuid,uuid,text,text,bigint,jsonb,jsonb)','EXECUTE') AS client_commit_denied,
    NOT has_function_privilege('anon','public.hisaab_service_sync_read(uuid,uuid,bigint,integer)','EXECUTE') AND
    NOT has_function_privilege('authenticated','public.hisaab_service_sync_read(uuid,uuid,bigint,integer)','EXECUTE') AS client_read_denied,
    NOT has_function_privilege('anon','public.hisaab_finalize_account_deletion(uuid,timestamptz)','EXECUTE') AND
    NOT has_function_privilege('authenticated','public.hisaab_finalize_account_deletion(uuid,timestamptz)','EXECUTE') AS client_finalizer_denied,
    has_function_privilege('service_role','public.hisaab_service_sync_read(uuid,uuid,bigint,integer)','EXECUTE') AND
    has_function_privilege('service_role','public.hisaab_sync_commit(uuid,uuid,text,text,bigint,jsonb,jsonb)','EXECUTE') AND
    has_function_privilege('service_role','public.hisaab_finalize_account_deletion(uuid,timestamptz)','EXECUTE') AS server_allowed
  `)).rows[0];
  if (
    result.tables !== 15 ||
    Object.entries(result).some(([name, value]) =>
      name !== "tables" && value !== true
    )
  ) {
    throw Error("Canonical database verification failed.");
  }
  return result;
}

export async function deployReviewedMigrations(
  db,
  checkpoint,
  verifiedPlan,
  now = Date.now(),
) {
  if (
    !Number.isFinite(now) ||
    !Number.isFinite(Date.parse(checkpoint.capturedAt)) ||
    now - Date.parse(checkpoint.capturedAt) > 3600000 ||
    now - Date.parse(checkpoint.capturedAt) < -60000 ||
    verifiedPlan.length !== 2
  ) throw Error("Fresh verified checkpoint required.");
  const expected = [
    ...checkpointVersions,
    ...verifiedPlan.map((row) => row.version),
  ];
  await db.query("BEGIN");
  try {
    await db.query(
      "SET LOCAL lock_timeout='5s'; SET LOCAL statement_timeout='20s'",
    );
    if (
      !(await db.query(
        "SELECT pg_try_advisory_xact_lock(1212764977,20261203) AS locked",
      )).rows[0].locked
    ) throw Error("Another rollout is active.");
    const current = await databaseInventory(db);
    const versions = current.migrations.map((row) => row.version);
    let alreadyApplied = false;
    if (JSON.stringify(versions) === JSON.stringify(expected)) {
      // Lost commit acknowledgements are reconciled, never re-executed.
      const saved = (await db.query(
        "SELECT version,statements FROM supabase_migrations.schema_migrations WHERE version=ANY($1::text[]) ORDER BY version",
        [verifiedPlan.map((row) => row.version)],
      )).rows;
      if (
        saved.some((row, index) =>
          row.statements?.length !== 1 ||
          digest(row.statements[0]) !== verifiedPlan[index].sha256
        )
      ) throw Error("Migration history mismatch.");
      alreadyApplied = true;
    } else {
      if (JSON.stringify(current) !== JSON.stringify(checkpoint.inventory)) {
        throw Error("Checkpoint inventory changed.");
      }
      for (const migration of verifiedPlan) {
        if (digest(migration.sql) !== migration.sha256) {
          throw Error("Migration source changed.");
        }
        await db.query(migration.sql);
        await db.query(
          "INSERT INTO supabase_migrations.schema_migrations(version,name,statements) VALUES($1,$2,$3::text[])",
          [migration.version, migration.name, [migration.sql]],
        );
      }
    }
    const verification = await verifyCanonicalDatabase(db);
    const final = await databaseInventory(db);
    if (
      JSON.stringify(final.migrations.map((row) => row.version)) !==
        JSON.stringify(expected) ||
      final.rows.some((row) =>
        ["public", "hisaab"].includes(row.schema) && row.count !== "0"
      )
    ) throw Error("Unexpected financial data.");
    // Existing identities, tokens and provider records are never rewritten.
    for (
      const row of checkpoint.inventory.rows.filter((row) =>
        row.schema === "auth"
      )
    ) {
      if (
        !final.rows.some((other) =>
          JSON.stringify(row) === JSON.stringify(other)
        )
      ) throw Error("Identity inventory changed.");
    }
    await db.query("COMMIT");
    return { alreadyApplied, migrations: final.migrations, verification };
  } catch (error) {
    await db.query("ROLLBACK").catch(() => {});
    throw error;
  }
}
