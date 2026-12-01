// Tests the actual unapplied application scaffold, not the older spike schema.
// Synthetic localhost data only. Does not provision Supabase or alter results.json.
// npm ci --ignore-scripts; node core-contract-test.mjs
// Current SQL contract regressions; historical baseline results remain untouched.
import EmbeddedPostgres from 'embedded-postgres';
import pg from 'pg';
import fs from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { randomUUID } from 'node:crypto';
import assert from 'node:assert/strict';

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
  // Financial probes use the synthetic verified-claims context, never a local
  // login-to-owner fallback. Hosted session checks are exercised below.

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

  await check('SQL07', 'Duplicate, negative and excessive allocations cannot partially post', async () => {
    for (const allocations of [
      [{obligation_id:'ob',amount_minor:'-100',expected_revision:'1'}],
      [{obligation_id:'ob',amount_minor:'5000',expected_revision:'1'},{obligation_id:'ob',amount_minor:'5000',expected_revision:'1'}],
      [{obligation_id:'ob',amount_minor:'20001',expected_revision:'1'}],
    ]) {
      await reset();
      const before = (await client.query('SELECT cursor::text FROM hisaab.vaults')).rows;
      let response;
      try { response = await command('settlement', { account_id:'a',person_id:'p',direction:'receivable',amount_minor:'10000',effective_date:'2026-12-01',allocations }); }
      catch { response = null; }
      assert.notEqual(response?.status,'accepted');
      if (response === null) assert.deepEqual((await client.query('SELECT cursor::text FROM hisaab.vaults')).rows,before);
      else { assert.equal(response.status,'review'); assert.equal((await client.query('SELECT count(*)::int AS n FROM hisaab.review_candidates')).rows[0].n,1); }
      assert.equal((await client.query("SELECT balance_minor::text FROM hisaab.accounts WHERE id='a'")).rows[0].balance_minor,'80000');
      assert.equal((await client.query("SELECT remaining_minor::text FROM hisaab.obligations WHERE id='ob'")).rows[0].remaining_minor,'20000');
    }
    return null;
  });
  await check('SQL08', 'Receipts are idempotent and changed retry intent is rejected', async () => {
    await reset();
    const id=randomUUID();
    const payload={id:'retry',name:'Cash',kind:'cash',amountMinor:'10000',date:'2026-12-01'};
    const call = p => client.query('SELECT hisaab.submit_command($1,$2,$3) AS result',[id,'create_account',p]);
    const first=(await call(payload)).rows[0].result;
    assert.deepEqual((await call(payload)).rows[0].result,first);
    await assert.rejects(() => call({...payload, amountMinor:'20000'}));
    assert.equal((await client.query("SELECT balance_minor::text FROM hisaab.accounts WHERE id='retry'")).rows[0].balance_minor,'10000');
    return null;
  });
  await check('SQL09', 'Archived transfer targets cannot receive new money', async () => {
    await reset();
    await command('create_account',{account_id:'b',name:'Cash',kind:'cash',opening_balance_minor:'0',opening_date:'2026-12-01'});
    await client.query("UPDATE hisaab.accounts SET archived=true WHERE id='b'");
    await assert.rejects(() => command('transfer',{from_account_id:'a',to_account_id:'b',amount_minor:'100',effective_date:'2026-12-01'}));
    assert.equal((await client.query("SELECT balance_minor::text FROM hisaab.accounts WHERE id='a'")).rows[0].balance_minor,'80000');
    return null;
  });

  // A local approximation of Supabase identity tables isolates authorization
  // policy tests from real identities. It does not prove hosted JWT exchange.
  await client.query(`CREATE ROLE authenticated NOLOGIN; CREATE ROLE anon NOLOGIN;
    CREATE SCHEMA auth;
    CREATE TABLE auth.users(id uuid PRIMARY KEY);
    CREATE TABLE auth.sessions(id uuid PRIMARY KEY,user_id uuid REFERENCES auth.users,not_after timestamptz);
    CREATE FUNCTION auth.uid() RETURNS uuid LANGUAGE sql STABLE AS
      $$ SELECT (nullif(current_setting('request.jwt.claims',true),'')::jsonb->>'sub')::uuid $$;`);
  await client.query(await fs.readFile(path.join(root,'../../supabase/migrations/20261201105904_secure_backend_access.sql'),'utf8'));
  const other='bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', session=randomUUID(), otherSession=randomUUID();
  await client.query('INSERT INTO auth.users VALUES($1),($2)',[owner,other]);
  await client.query('INSERT INTO auth.sessions(id,user_id) VALUES($1,$2),($3,$4)',[session,owner,otherSession,other]);
  await client.query('INSERT INTO hisaab.profiles(owner_id,display_name) VALUES($1,$2),($3,$4)',[owner,'Synthetic A',other,'Synthetic B']);
  async function asUser(who, sid, sql, values=[]) {
    await client.query('BEGIN');
    try {
      await client.query("SELECT set_config('request.jwt.claims',$1,true)",[JSON.stringify({sub:who,session_id:sid})]);
      await client.query('SET LOCAL ROLE authenticated');
      return await client.query(sql, values);
    } finally { await client.query('ROLLBACK'); }
  }
  await check('SQL10','Client roles cannot invoke unfinished financial RPCs or mutate money directly',async()=>{
    await assert.rejects(()=>asUser(owner,session,"SELECT hisaab.submit_command($1,'expense',$2)",[randomUUID(),{}]));
    await assert.rejects(()=>asUser(owner,session,'UPDATE hisaab.accounts SET balance_minor=0'));
    await client.query('SET ROLE anon');
    try { await assert.rejects(()=>client.query("SELECT hisaab.bootstrap_vault('PKR')")); }
    finally { await client.query('RESET ROLE'); }
    return null;
  });
  await check('SQL11','Profile RLS separates two users and prevents owner reassignment',async()=>{
    assert.deepEqual((await asUser(owner,session,'SELECT display_name FROM hisaab.profiles')).rows,[{display_name:'Synthetic A'}]);
    assert.deepEqual((await asUser(other,otherSession,'SELECT display_name FROM hisaab.profiles')).rows,[{display_name:'Synthetic B'}]);
    const changed=await asUser(owner,session,"UPDATE hisaab.profiles SET display_name='changed' WHERE owner_id=$1",[other]);
    assert.equal(changed.rowCount,0);
    await assert.rejects(()=>asUser(owner,session,'UPDATE hisaab.profiles SET owner_id=$1',[other]));
    return null;
  });
  await check('SQL12','Missing, revoked, mismatched and expired sessions fail closed',async()=>{
    for(const sid of [null,randomUUID(),otherSession]) {
      assert.equal((await asUser(owner,sid,'SELECT hisaab.actor() AS actor')).rows[0].actor,null);
      assert.equal((await asUser(owner,sid,'SELECT * FROM hisaab.profiles')).rows.length,0);
    }
    await client.query("UPDATE auth.sessions SET not_after=now()-interval '1 minute' WHERE id=$1",[session]);
    assert.equal((await asUser(owner,session,'SELECT hisaab.actor() AS actor')).rows[0].actor,null);
    await client.query('UPDATE auth.sessions SET not_after=null WHERE id=$1',[session]);
    await client.query('INSERT INTO hisaab.deletion_register(owner_id) VALUES($1)',[owner]);
    assert.equal((await asUser(owner,session,'SELECT hisaab.actor() AS actor')).rows[0].actor,null);
    assert.equal((await asUser(owner,session,'SELECT * FROM hisaab.profiles')).rows.length,0);
    return null;
  });
  await client.query(await fs.readFile(path.join(root,'../../supabase/migrations/20261201110104_backend_relation_indexes.sql'),'utf8'));
  await check('SQL13','All application relations enforce RLS; legacy identity mapping is gone',async()=>{
    const relations=(await client.query("SELECT relname, relrowsecurity, relforcerowsecurity FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='hisaab' AND c.relkind='r'")).rows;
    assert.equal(relations.length,13);
    assert(relations.every(r=>r.relrowsecurity&&r.relforcerowsecurity));
    assert(!relations.some(r=>r.relname==='local_identities'));
    return null;
  });

  const output = { checkedAt: new Date().toISOString(), engine, node: process.version,
    port, bind: '127.0.0.1', source: 'supabase/migrations/20261201105901_hisaab_core.sql',
    results, limitations: [
      'Synthetic standalone PostgreSQL, no hosted Supabase/PostgREST/JWT integration.',
      'Financial probes use an administrator; role tests use synthetic auth/session tables and actual hardened policies.',
      'Partial command coverage only. Canonical change projection, multi-device transport, complete command mapping and hosted recovery remain incomplete.',
    ] };
  await fs.writeFile(path.join(root, '../../docs/feasibility/core-contract-results.json'), JSON.stringify(output, null, 2) + '\n');
  console.log(JSON.stringify(output, null, 2));
  if (results.some(r => r.status !== 'PASS')) process.exitCode = 1;
} finally {
  await client?.end();
  if (started) await cluster.stop();
  await fs.writeFile(path.join(databaseDir, 'review.log'), log.join('\n')).catch(() => {});
}
