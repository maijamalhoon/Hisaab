import fs from "node:fs/promises";
import {
  checkpointStage,
  checkpointVersions,
  databaseInventory,
  digest,
} from "./database_checkpoint.mjs";

export async function reviewedMigrationPlan(versions = checkpointVersions) {
  const stage = checkpointStage(versions);
  if (stage < 0) throw Error("Unreviewed migration baseline.");
  const result = [];
  for (
    const filename of (stage === 0
      ? [
        "20261202062302_canonical_command_sync.sql",
        "20261202114456_independent_deletion_journal.sql",
      ]
      : stage === 1
      ? ["20261203114728_archive_worker_access.sql"]
      : stage === 2
      ? ["20261203124320_device_migration_batch.sql"]
      : stage === 3
      ? ["20261203135220_versioned_sync_wire.sql"]
      : [])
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

export async function verifyArchiveWorkerAccess(
  db,
  { loginEnabled = false, now = Date.now() } = {},
) {
  const role = (await db.query(
    "SELECT rolcanlogin,rolsuper,rolcreatedb,rolcreaterole,rolinherit,rolreplication,rolbypassrls,rolconnlimit,rolvaliduntil FROM pg_roles WHERE rolname='hisaab_archive_worker'",
  )).rows[0];
  if (
    !role || role.rolcanlogin !== loginEnabled || role.rolsuper ||
    role.rolcreatedb ||
    role.rolcreaterole || role.rolinherit || role.rolreplication ||
    role.rolbypassrls || role.rolconnlimit !== 2
  ) throw Error("Worker role verification failed.");
  if (
    loginEnabled && (!(role.rolvaliduntil instanceof Date) ||
      role.rolvaliduntil.getTime() <= now ||
      role.rolvaliduntil.getTime() > now + 90 * 86400000)
  ) {
    throw Error("Bounded worker credential required.");
  }
  const permissions = (await db.query(`SELECT
    NOT EXISTS(SELECT 1 FROM pg_roles WHERE rolname IN ('anon','authenticated','authenticator','service_role')
      AND pg_has_role(oid,'hisaab_archive_worker','MEMBER')) AS isolated,
    NOT has_table_privilege('hisaab_archive_worker','auth.users','SELECT') AND
    NOT has_table_privilege('hisaab_archive_worker','auth.sessions','SELECT') AS auth_denied,
    NOT EXISTS(SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
      WHERE n.nspname='hisaab' AND c.relkind IN ('r','p') AND
        (has_any_column_privilege('hisaab_archive_worker',c.oid,'INSERT,UPDATE,REFERENCES') OR
         has_table_privilege('hisaab_archive_worker',c.oid,'DELETE,TRUNCATE,TRIGGER') OR
         (c.relname NOT IN ('sync_spaces','sync_receipts','deletion_register') AND
          has_any_column_privilege('hisaab_archive_worker',c.oid,'SELECT')))) AS only_recovery_reads,
    has_table_privilege('hisaab_archive_worker','hisaab.sync_spaces','SELECT') AND
    has_table_privilege('hisaab_archive_worker','hisaab.sync_receipts','SELECT') AND
    has_table_privilege('hisaab_archive_worker','hisaab.deletion_register','SELECT') AS reads_allowed,
    NOT has_function_privilege('hisaab_archive_worker','public.hisaab_sync_commit(uuid,uuid,text,text,bigint,jsonb,jsonb)','EXECUTE') AS commit_denied,
    has_function_privilege('hisaab_archive_worker','public.hisaab_finalize_account_deletion(uuid,timestamptz)','EXECUTE') AND
    has_function_privilege('hisaab_archive_worker','hisaab.finalize_account_deletion(uuid,timestamptz)','EXECUTE') AS finalizer_allowed
  `)).rows[0];
  if (Object.values(permissions).some((value) => value !== true)) {
    throw Object.assign(Error("Worker grants verification failed."), {
      failedChecks: Object.entries(permissions).filter(([, value]) =>
        value !== true
      ).map(([name]) => name),
    });
  }
  return {
    noLogin: !role.rolcanlogin,
    noBypassRls: true,
    connectionLimit: 2,
    ...permissions,
  };
}

export async function verifyCanonicalDatabase(db) {
  const result = (await db.query(`SELECT
    (SELECT count(*)::int FROM pg_tables WHERE schemaname='hisaab') AS tables,
    to_regclass('hisaab.sync_wire_deltas') IS NOT NULL AS wire,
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
    result.tables !== (result.wire ? 16 : 15) ||
    Object.entries(result).some(([name, value]) =>
      !["tables", "wire"].includes(name) && value !== true
    )
  ) {
    throw Error("Canonical database verification failed.");
  }
  return result;
}

export async function verifyDeviceMigrationAccess(db) {
  const result = (await db.query(`SELECT
    NOT EXISTS(SELECT 1 FROM unnest(ARRAY['anon','authenticated','hisaab_archive_worker']) r,
      unnest(ARRAY['public.hisaab_migrate_device(uuid,uuid,text,text,integer,jsonb,jsonb)',
        'hisaab.migrate_device(uuid,uuid,text,text,integer,jsonb,jsonb)']) f
      WHERE has_function_privilege(r,f,'EXECUTE')) AS clients_and_archive_denied,
    has_function_privilege('service_role','public.hisaab_migrate_device(uuid,uuid,text,text,integer,jsonb,jsonb)','EXECUTE') AND
      has_function_privilege('service_role','hisaab.migrate_device(uuid,uuid,text,text,integer,jsonb,jsonb)','EXECUTE') AS server_allowed,
    (SELECT prosecdef AND proconfig @> ARRAY['search_path=pg_catalog'] FROM pg_proc
      WHERE oid='hisaab.migrate_device(uuid,uuid,text,text,integer,jsonb,jsonb)'::regprocedure) AS private_definer,
    (SELECT NOT prosecdef AND proconfig @> ARRAY['search_path=pg_catalog'] FROM pg_proc
      WHERE oid='public.hisaab_migrate_device(uuid,uuid,text,text,integer,jsonb,jsonb)'::regprocedure) AS public_invoker
  `)).rows[0];
  if (Object.values(result).some((value) => value !== true)) {
    throw Error("Device migration access verification failed.");
  }
  return result;
}

export async function verifyWireAccess(db) {
  const signatures = [
    "hisaab.service_wire_read(uuid,uuid,bigint,integer,text)",
    "public.hisaab_service_wire_read(uuid,uuid,bigint,integer,text)",
    "hisaab.service_compute_read(uuid,uuid)",
    "public.hisaab_service_compute_read(uuid,uuid)",
    "hisaab.commit_wire_command(uuid,uuid,text,text,bigint,jsonb,jsonb,text,jsonb)",
    "public.hisaab_wire_commit(uuid,uuid,text,text,bigint,jsonb,jsonb,text,jsonb)",
    "hisaab.service_photo_read(uuid,uuid,jsonb)",
    "public.hisaab_service_photo_read(uuid,uuid,jsonb)",
  ];
  const result = (await db.query(
    `SELECT
    NOT EXISTS(SELECT 1 FROM unnest(ARRAY['anon','authenticated','hisaab_archive_worker']) r,
      unnest($1::text[]) f WHERE has_function_privilege(r,f,'EXECUTE')) AS clients_and_archive_denied,
    NOT EXISTS(SELECT 1 FROM unnest($1::text[]) f WHERE NOT has_function_privilege('service_role',f,'EXECUTE')) AS server_allowed,
    (SELECT count(*)=2 FROM pg_trigger WHERE tgrelid='hisaab.sync_spaces'::regclass AND tgenabled IN('O','A') AND
      ((tgname='stamp_wire_projection' AND tgfoid='hisaab.stamp_wire_projection()'::regprocedure) OR
       (tgname='record_wire_delta' AND tgfoid='hisaab.record_wire_delta()'::regprocedure))) AS cache_triggers_enabled,
    EXISTS(SELECT 1 FROM pg_constraint WHERE conrelid='hisaab.sync_wire_deltas'::regclass AND
      contype='f' AND confrelid='hisaab.sync_spaces'::regclass AND confdeltype='c') AS owner_deletion_cascades,
    (SELECT relrowsecurity AND relforcerowsecurity FROM pg_class WHERE oid='hisaab.sync_wire_deltas'::regclass) AS derived_rls
  `,
    [signatures],
  )).rows[0];
  if (Object.values(result).some((value) => value !== true)) {
    throw Error("Wire access verification failed.");
  }
  return result;
}

export async function deployReviewedMigrations(
  db,
  checkpoint,
  verifiedPlan,
  now = Date.now(),
) {
  const base = checkpoint.inventory?.migrations?.map((row) => row.version);
  const stage = checkpointStage(base);
  if (
    stage < 0 || stage > 3 ||
    !Number.isFinite(now) ||
    !Number.isFinite(Date.parse(checkpoint.capturedAt)) ||
    now - Date.parse(checkpoint.capturedAt) > 3600000 ||
    now - Date.parse(checkpoint.capturedAt) < -60000 ||
    verifiedPlan.length !== (stage === 0 ? 2 : 1) ||
    JSON.stringify(verifiedPlan.map((row) => row.version)) !==
      JSON.stringify(
        stage === 0
          ? ["20261202062302", "20261202114456"]
          : stage === 1
          ? ["20261203114728"]
          : stage === 2
          ? ["20261203124320"]
          : ["20261203135220"],
      )
  ) throw Error("Fresh verified checkpoint required.");
  const expected = [
    ...base,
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
    const inventoryOptions = {
      includeTriggers: checkpoint.inventory.triggersSha256 !== undefined,
    };
    if (stage === 3 && !inventoryOptions.includeTriggers) {
      throw Error("Trigger inventory required.");
    }
    const current = await databaseInventory(db, inventoryOptions);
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
    const archiveWorker = stage >= 1
      ? await verifyArchiveWorkerAccess(db)
      : undefined;
    const deviceMigration = stage >= 2
      ? await verifyDeviceMigrationAccess(db)
      : undefined;
    const wire = stage === 3 ? await verifyWireAccess(db) : undefined;
    const final = await databaseInventory(db, inventoryOptions);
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
    return {
      alreadyApplied,
      migrations: final.migrations,
      verification,
      archiveWorker,
      deviceMigration,
      wire,
    };
  } catch (error) {
    await db.query("ROLLBACK").catch(() => {});
    throw error;
  }
}
