// Tests the actual unapplied application scaffold, not the older spike schema.
// Synthetic localhost data only. Does not provision Supabase or alter results.json.
// npm ci --ignore-scripts; node review-scaffold.mjs
// FAIL means a required invariant is violated by the unchanged scaffold.
import EmbeddedPostgres from 'embedded-postgres';
import pg from 'pg';
import fs from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { randomUUID } from 'node:crypto';

const root = path.dirname(fileURLToPath(import.meta.url));
const port = 56440;
const owner = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
const databaseDir = path.join(root, 'runtime', `scaffold-review-${Date.now()}`);
const results = [];
const log = [];
const cluster = new EmbeddedPostgres({
  databaseDir, user: 'review_admin', password: 'synthetic-local-review-only',
  port, persistent: true, authMethod: 'scram-sha-256',
  createPostgresUser: false, autoRehydrateSymlinks: true,
  postgresFlags: ['-h', '127.0.0.1'],
  onLog: m => log.push(String(m)), onError: m => log.push(String(m)),
});
let client;
let started = false;
async function check(id, requirement, probe) {
  try {
    const observed = await probe();
    results.push({ id, requirement, status: observed === null ? 'PASS' : 'FAIL', observed });
  } catch (error) {
    results.push({ id, requirement, status: 'ERROR', observed: error.message });
  }
}
async function command(kind, payload) {
  return (await client.query('SELECT hisaab.submit_command($1,$2,$3) AS result',
    [randomUUID(), kind, payload])).rows[0].result;
}
async function reset() {
  await client.query('TRUNCATE hisaab.vaults CASCADE');
  await client.query("SELECT hisaab.bootstrap_vault('PKR')");
  await command('upsert_person', { id: 'p', name: 'Synthetic A' });
  await command('upsert_person', { id: 'q', name: 'Synthetic B' });
  await command('create_account', { account_id: 'a', name: 'Bank', kind: 'bank',
    opening_balance_minor: '100000', opening_date: '2026-12-01' });
  await command('lend', { account_id: 'a', person_id: 'p', obligation_id: 'ob',
    amount_minor: '20000', effective_date: '2026-12-01' });
}
try {
  await fs.mkdir(databaseDir, { recursive: true });
  await cluster.initialise();
  await cluster.start();
  started = true;
  client = new pg.Client({ host: '127.0.0.1', port, database: 'postgres',
    user: 'review_admin', password: 'synthetic-local-review-only' });
  await client.connect();
  const engine = (await client.query('SELECT version() AS version')).rows[0].version;
  await client.query(await fs.readFile(path.join(root, '../../supabase/migrations/20261201105901_hisaab_core.sql'), 'utf8'));

  await check('SQL01', 'Actor recognizes standard request.jwt.claims sub', async () => {
    await client.query("SELECT set_config('request.jwt.claims',$1,false)", [JSON.stringify({ sub: owner })]);
    const actor = (await client.query('SELECT hisaab.actor()::text AS actor')).rows[0].actor;
    return actor === owner ? null : { actor, suppliedSub: owner };
  });
  // The remaining tests intentionally use the scaffold's standalone login route.
  await client.query('INSERT INTO hisaab.local_identities VALUES (current_user,$1)', [owner]);

  await check('SQL02', 'Allocation total cannot exceed actual receipt', async () => {
    await reset();
    try {
      await command('settlement', { account_id: 'a', person_id: 'p',
        direction: 'receivable', amount_minor: '10000', effective_date: '2026-12-01',
        allocations: [{ obligation_id: 'ob', amount_minor: '20000', expected_revision: '1' }] });
    } catch { return null; }
    const row = (await client.query("SELECT a.balance_minor::text AS cash_minor, o.remaining_minor::text AS receivable_minor FROM hisaab.accounts a JOIN hisaab.obligations o USING(owner_id) WHERE a.id='a' AND o.id='ob'")).rows[0];
    return BigInt(row.cash_minor) + BigInt(row.receivable_minor) === 100000n ? null : row;
  });

  await check('SQL03', 'Allocation must match person and direction', async () => {
    await reset();
    try {
      const result = await command('settlement', { account_id: 'a', person_id: 'q',
        direction: 'payable', amount_minor: '10000', effective_date: '2026-12-01',
        allocations: [{ obligation_id: 'ob', amount_minor: '10000', expected_revision: '1' }] });
      return { status: result.status, allocatedTo: 'p receivable', submittedAs: 'q payable' };
    } catch { return null; }
  });

  await check('SQL04', 'Missing expected revision cannot bypass conflict checks', async () => {
    await reset();
    try {
      const result = await command('settlement', { account_id: 'a', person_id: 'p',
        direction: 'receivable', amount_minor: '10000', effective_date: '2026-12-01',
        allocations: [{ obligation_id: 'ob', amount_minor: '10000' }] });
      return result.status === 'accepted' ? { status: result.status, expectedRevision: 'absent' } : null;
    } catch { return null; }
  });

  await check('SQL05', 'Paginated pull cursor covers only delivered groups', async () => {
    await reset();
    const result = (await client.query('SELECT hisaab.pull_changes(0,1) AS result')).rows[0].result;
    const delivered = result.groups.at(-1)?.cursor;
    return delivered === result.latest_cursor ? null : {
      deliveredCursor: delivered, advertisedLatestCursor: result.latest_cursor,
      deliveredGroups: result.groups.length,
    };
  });

  await check('SQL06', 'Current client create-account payload is compatible', async () => {
    await reset();
    try {
      const result = await command('create_account', { id: 'client_account', name: 'Cash',
        kind: 'cash', amountMinor: '10000', date: '2026-12-01' });
      return result.status === 'accepted' ? null : result;
    } catch (error) { return { rejectedBy: error.message }; }
  });

  const output = { checkedAt: new Date().toISOString(), engine, node: process.version,
    port, bind: '127.0.0.1', source: 'supabase/migrations/20261201105901_hisaab_core.sql',
    results, limitations: [
      'Synthetic standalone PostgreSQL, no hosted Supabase/PostgREST/JWT integration.',
      'Admin execution tests financial rules; does not establish client grants or deployed RLS.',
      'SQL05 identifies the cursor contract hazard when combined with the current client.',
    ] };
  await fs.writeFile(path.join(root, '../../docs/feasibility/review-scaffold-results.json'), JSON.stringify(output, null, 2) + '\n');
  console.log(JSON.stringify(output, null, 2));
  if (results.some(r => r.status !== 'PASS')) process.exitCode = 1;
} finally {
  await client?.end();
  if (started) await cluster.stop();
  await fs.writeFile(path.join(databaseDir, 'review.log'), log.join('\n')).catch(() => {});
}
