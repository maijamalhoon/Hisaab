// Explicit audit diagnostic for the unapplied scaffold, not the older protocol spike.
// Synthetic isolated cluster only; no hosted service or production credentials.
// Prints observations (including known failures); does not certify the backend.
import EmbeddedPostgres from "embedded-postgres";
import { readFile } from "node:fs/promises";
import { randomBytes, randomUUID } from "node:crypto";
import { fileURLToPath } from "node:url";
const cluster = new EmbeddedPostgres({
  databaseDir: fileURLToPath(
    new URL("./runtime/review-" + randomUUID(), import.meta.url),
  ),
  user: "postgres",
  password: randomBytes(32).toString("hex"),
  port: 56440,
  persistent: false,
  autoRehydrateSymlinks: true,
  postgresFlags: [
    "-h",
    "127.0.0.1",
    ...(process.platform === "win32" ? [] : ["-k", ""]),
  ],
  onLog: () => {},
  onError: () => {},
});
const evidence = {};
let db;
try {
  await cluster.initialise();
  await cluster.start();
  db = cluster.getPgClient();
  await db.connect();
  evidence.version = (await db.query("select version()")).rows[0].version;
  await db.query("CREATE ROLE authenticated NOLOGIN");
  await db.query(
    await readFile(
      new URL(
        "../../supabase/migrations/20261201105901_hisaab_core.sql",
        import.meta.url,
      ),
      "utf8",
    ),
  );
  evidence.migrationApplied = true;
  evidence.authenticatedPrivileges = (
    await db.query(
      "select has_schema_privilege('authenticated','hisaab','USAGE') as schema_usage, has_function_privilege('authenticated','hisaab.submit_command(uuid,text,jsonb)','EXECUTE') as function_execute",
    )
  ).rows[0];
  const who = "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa";
  await db.query("select set_config('request.jwt.claims',$1,false)", [
    JSON.stringify({ sub: who, role: "authenticated" }),
  ]);
  evidence.actorWithClaimsJson = (
    await db.query("select hisaab.actor()")
  ).rows[0].actor;
  await db.query("select set_config('request.jwt.claim.sub',$1,false)", [who]);
  await db.query("select hisaab.bootstrap_vault('PKR')");
  const cmd = async (kind, p) =>
    (
      await db.query("select hisaab.submit_command($1,$2,$3) as result", [
        randomUUID(),
        kind,
        p,
      ])
    ).rows[0].result;
  try {
    await cmd("create_account", {
      id: "clientShape",
      name: "Bank",
      kind: "bank",
      amountMinor: "100000",
      date: "2026-11-01",
    });
    evidence.currentClientPayload = "accepted";
  } catch (e) {
    evidence.currentClientPayload = e.message;
  }
  await cmd("create_account", {
    account_id: "a",
    name: "Bank",
    kind: "bank",
    opening_balance_minor: "100000",
    opening_date: "2026-11-01",
  });
  for (const id of ["p", "q"]) await cmd("upsert_person", { id, name: id });
  await cmd("lend", {
    account_id: "a",
    person_id: "p",
    obligation_id: "o",
    amount_minor: "20000",
    effective_date: "2026-11-02",
  });
  evidence.overAllocationResponse = await cmd("settlement", {
    account_id: "a",
    person_id: "q",
    direction: "payable",
    amount_minor: "10000",
    effective_date: "2026-11-03",
    allocations: [
      { obligation_id: "o", amount_minor: "20000", expected_revision: "1" },
    ],
  });
  evidence.afterMalformedSettlement = (
    await db.query(
      "select a.balance_minor::text,o.remaining_minor::text from hisaab.accounts a cross join hisaab.obligations o",
    )
  ).rows;
  const page = (await db.query("select hisaab.pull_changes(0,2) as result"))
    .rows[0].result;
  evidence.limitedPull = {
    latest: page.latest_cursor,
    deliveredCursors: page.groups.map((g) => g.cursor),
  };
  const capacityWho = "bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb";
  await db.query("select set_config('request.jwt.claim.sub',$1,false)", [
    capacityWho,
  ]);
  await db.query("select hisaab.bootstrap_vault('PKR')");
  await cmd("create_account", {
    account_id: "capacity",
    name: "Synthetic capacity bank",
    kind: "bank",
    opening_balance_minor: "100000000",
    opening_date: "2026-11-01",
  });
  const size = async () =>
    (
      await db.query(
        "select sum(pg_total_relation_size(c.oid))::text as bytes from pg_class c join pg_namespace n on n.oid=c.relnamespace where n.nspname='hisaab' and c.relkind='r'",
      )
    ).rows[0].bytes;
  const before = BigInt(await size());
  await db.query(
    "DO $$ BEGIN FOR i IN 1..1000 LOOP PERFORM hisaab.submit_command(gen_random_uuid(),'expense',jsonb_build_object('account_id','capacity','amount_minor','100','effective_date','2026-11-02','category_id','cat_food','note','Synthetic purchase')); END LOOP; END $$",
  );
  const after = BigInt(await size());
  evidence.capacitySample = {
    operations: 1000,
    tableAndIndexBytesBefore: before.toString(),
    tableAndIndexBytesAfter: after.toString(),
    deltaBytes: (after - before).toString(),
    bytesPerOperation: Number(after - before) / 1000,
    illustrative500Users1000OperationsBytes: (
      (after - before) *
      500n
    ).toString(),
    limitations:
      "One synthetic vault; marginal pages/indexes including receipts and feed, not a concurrency benchmark or 500-user capacity proof; no photos/backup egress measured.",
  };
  await db.query("select set_config('request.jwt.claim.sub',$1,false)", [who]);
  await db.query("select hisaab.request_account_deletion()");
  // Diagnostic SELECT grant only, absent from the migration. Test policy separately from missing grants.
  await db.query(
    "GRANT USAGE ON SCHEMA hisaab TO authenticated; GRANT SELECT ON hisaab.accounts TO authenticated",
  );
  await db.query("SET ROLE authenticated");
  evidence.rowsReadableAfterDeletionIfReadAccessGranted = (
    await db.query("select id from hisaab.accounts")
  ).rows;
  await db.query("RESET ROLE");
} catch (e) {
  evidence.error = e.stack;
} finally {
  if (db) await db.end();
  await cluster.stop().catch(() => {});
}
if (evidence.error) process.exitCode = 1;
console.log(JSON.stringify(evidence, null, 2));
