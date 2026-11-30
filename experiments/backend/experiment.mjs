import EmbeddedPostgres from 'embedded-postgres';
import pg from 'pg';
import assert from 'node:assert/strict';
import fs from 'node:fs/promises';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
import {randomUUID} from 'node:crypto';
const root=path.dirname(fileURLToPath(import.meta.url));
const dir=path.join(root,'runtime',`run-${Date.now()}`);
const log=[]; const cases=[]; const clients=[];
const port=56439;
const cluster=new EmbeddedPostgres({databaseDir:dir,user:'spike_admin',password:'localhost-admin-spike-only',port,persistent:true,authMethod:'scram-sha-256',createPostgresUser:false,autoRehydrateSymlinks:true,postgresFlags:['-h','127.0.0.1'],onLog:m=>log.push(String(m)),onError:m=>log.push(String(m))});
async function connect(user='spike_admin'){
 const c=new pg.Client({host:'127.0.0.1',port,database:'postgres',user,password:user==='spike_admin'?'localhost-admin-spike-only':user==='spike_a'?'localhost-spike-a-only':'localhost-spike-b-only'});
 await c.connect();clients.push(c);return c;
}
const submit=async(c,p,op=randomUUID())=>(await c.query('SELECT spike.submit($1::uuid,$2::jsonb) AS result',[op,JSON.stringify(p)])).rows[0].result;
const scalar=async(c,sql)=>(await c.query(sql)).rows[0];
async function test(name,fn){await fn();cases.push({name,status:'PASS'});console.log('PASS',name);}
async function denied(c,sql,args=[]){await assert.rejects(()=>c.query(sql,args),e=>e.code==='42501');}
let started=false,version;
try{
 await fs.mkdir(dir,{recursive:true});await cluster.initialise();await cluster.start();started=true;
 const admin=await connect();version=(await scalar(admin,'SELECT version() AS version')).version;
 console.log(version);
 await admin.query(await fs.readFile(path.join(root,'schema.sql'),'utf8'));
 const a=await connect('spike_a'),a2=await connect('spike_a'),b=await connect('spike_b');
 await test('owner RLS isolates vault, obligations, receipts and change feed',async()=>{
  assert.equal((await scalar(a,'SELECT count(*)::text AS n FROM spike.vault')).n,'1');
  assert.equal((await scalar(b,'SELECT count(*)::text AS n FROM spike.vault')).n,'1');
  assert.equal((await scalar(a,"SELECT count(*)::text AS n FROM spike.obligation WHERE id='private-loan'")).n,'0');
  assert.equal((await scalar(b,"SELECT count(*)::text AS n FROM spike.obligation WHERE id='loan'")).n,'0');
  await denied(a,'SELECT * FROM spike.identities');
  await assert.rejects(()=>submit(a,{kind:'income',amount:'1',owner_id:'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb'}),/owner_id_not_accepted/);
  await assert.rejects(()=>submit(a,{kind:'repay',amount:'1',obligation:'private-loan',expected_version:'1'}),/obligation_unavailable/);
  await a.query("SELECT set_config('request.jwt.claim.sub','bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',false)");
  assert.equal((await scalar(a,'SELECT spike.actor()::text AS owner')).owner,'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
 });
 await test('clients cannot bypass commands with direct mutations or privileged function',async()=>{
  for(const table of ['vault','obligation','receipt','allocation','candidate','change']){
   await denied(a,`DELETE FROM spike.${table}`);
   await denied(a,`UPDATE spike.${table} SET owner_id=owner_id`);
  }
  await denied(a,"INSERT INTO spike.vault VALUES('cccccccc-cccc-4ccc-8ccc-cccccccccccc',0,0)");
  await denied(a,'SET ROLE spike_executor');
 });
 await test('exact bigint strings above JavaScript safe integer survive posting and reads',async()=>{
  const r=await submit(b,{kind:'income',amount:'9007199254740993'});
  assert.equal(r.cash,'9007199254940993');
  assert.equal((await scalar(b,'SELECT cash FROM spike.vault')).cash,'9007199254940993');
  for(const amount of [undefined,null,1,'1.5','123abc','1e309','-1','0','9223372036854775808'])await assert.rejects(()=>submit(a,{kind:'income',amount}));
  for(const expected_version of [undefined,null,1,'0','1.5'])await assert.rejects(()=>submit(a,{kind:'edit',obligation:'loan',amount:'1000',expected_version}));
 });
 await test('duplicate retry returns exact receipt; altered payload same operation ID rejected',async()=>{
  const op=randomUUID(),p={kind:'income',amount:'7'};
  const first=await submit(a,p,op);assert.deepEqual(await submit(a,p,op),first);
  await assert.rejects(()=>submit(a,{...p,amount:'8'},op),/operation_payload_mismatch/);
  assert.equal((await scalar(a,'SELECT cash FROM spike.vault')).cash,'100007');
  assert.equal((await a.query('SELECT count(*)::text AS n FROM spike.receipt WHERE op_id=$1',[op])).rows[0].n,'1');
 });
 await test('simultaneous independent commands both commit exactly once',async()=>{
  const rs=await Promise.all([submit(a,{kind:'income',amount:'100'}),submit(a2,{kind:'income',amount:'200'})]);
  assert.equal(new Set(rs.map(r=>r.cursor)).size,2);
  assert.equal((await scalar(a,'SELECT cash FROM spike.vault')).cash,'100307');
 });
 await test('stale edit retained as review candidate without overwriting accepted amount',async()=>{
  await admin.query("INSERT INTO spike.obligation VALUES('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','edit-target','payable',500,1)");
  const outcomes=await Promise.all([submit(a,{kind:'edit',obligation:'edit-target',amount:'550',expected_version:'1'}),submit(a2,{kind:'edit',obligation:'edit-target',amount:'600',expected_version:'1'})]);
  assert.equal(outcomes.filter(r=>r.status==='accepted').length,1);assert.equal(outcomes.filter(r=>r.status==='review').length,1);
  const o=await scalar(a,"SELECT remaining,version FROM spike.obligation WHERE id='edit-target'");
  assert.equal(o.version,'2');assert.ok(['550','600'].includes(o.remaining));
  assert.equal((await scalar(a,"SELECT count(*)::text AS n FROM spike.candidate WHERE payload->>'obligation'='edit-target'")).n,'1');
 });
 await test('two offline 600 repayments against 1000 require review; confirmed 400+200 split atomic',async()=>{
  const op1=randomUUID(),op2=randomUUID(),p={kind:'repay',amount:'600',obligation:'loan',expected_version:'1'};
  const outcomes=await Promise.all([submit(a,p,op1),submit(a2,p,op2)]);
  assert.equal(outcomes.filter(r=>r.status==='accepted').length,1);assert.equal(outcomes.filter(r=>r.status==='review').length,1);
  assert.equal((await scalar(a,"SELECT remaining FROM spike.obligation WHERE id='loan'")).remaining,'400');
  const review=await scalar(a,"SELECT payload,reason FROM spike.candidate WHERE payload->>'obligation'='loan'");assert.deepEqual(review.payload,p);
  const before=(await scalar(a,'SELECT cash FROM spike.vault')).cash;
  const splitOp=randomUUID(),r=await submit(a,{...p,expected_version:'2',confirm_excess:true},splitOp);
  assert.equal(r.status,'accepted');assert.equal(r.excess,'200');
  assert.equal((await scalar(a,"SELECT remaining FROM spike.obligation WHERE id='loan'")).remaining,'0');
  assert.equal((await a.query('SELECT remaining,direction FROM spike.obligation WHERE id=$1',['owed-back-'+splitOp])).rows[0].remaining,'200');
  assert.equal((await a.query('SELECT amount FROM spike.allocation WHERE op_id=$1',[splitOp])).rows[0].amount,'400');
  assert.equal(BigInt((await scalar(a,'SELECT cash FROM spike.vault')).cash),BigInt(before)-600n);
  assert.equal((await a.query('SELECT count(*)::text AS n FROM spike.receipt WHERE op_id=$1',[splitOp])).rows[0].n,'1');
 });
 await test('fault after financial mutation rolls back cash, allocation, obligation, receipt and cursor',async()=>{
  await admin.query("INSERT INTO spike.obligation VALUES('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','fault-loan','payable',500,1)");
  const before=await scalar(a,'SELECT cash,cursor FROM spike.vault'),op=randomUUID();
  await assert.rejects(()=>submit(a,{kind:'repay',amount:'100',obligation:'fault-loan',expected_version:'1',inject_fault:true},op),/injected_posting_fault/);
  assert.deepEqual(await scalar(a,'SELECT cash,cursor FROM spike.vault'),before);
  assert.equal((await scalar(a,"SELECT remaining FROM spike.obligation WHERE id='fault-loan'")).remaining,'500');
  for(const table of ['allocation','receipt','change'])assert.equal((await a.query(`SELECT count(*)::text AS n FROM spike.${table} WHERE op_id=$1`,[op])).rows[0].n,'0');
 });
 await test('per-vault cursor cannot become visible out of commit order',async()=>{
  const before=await scalar(a,'SELECT cursor FROM spike.vault');await a.query('BEGIN');
  const r1=await submit(a,{kind:'income',amount:'1'});
  let settled=false;const pending=submit(a2,{kind:'income',amount:'2'}).finally(()=>settled=true);
  // Wait only for server lock evidence, not guessed timing.
  const waiter=await connect();let blocked=false;
  for(let i=0;i<100;i++){
   const rows=(await waiter.query("SELECT wait_event_type FROM pg_stat_activity WHERE usename='spike_a' AND state='active' AND wait_event_type='Lock'")).rows;
   if(rows.length){blocked=true;break;}await new Promise(resolve=>setTimeout(resolve,20));
  }
  assert.equal(blocked,true);assert.equal(settled,false);
  const read=await connect('spike_a');assert.equal((await scalar(read,'SELECT cursor FROM spike.vault')).cursor,before.cursor);
  await a.query('COMMIT');const r2=await pending;
  assert.equal(BigInt(r1.cursor),BigInt(before.cursor)+1n);assert.equal(BigInt(r2.cursor),BigInt(r1.cursor)+1n);
  const feed=(await read.query('SELECT cursor FROM spike.change WHERE cursor>$1 ORDER BY cursor',[before.cursor])).rows.map(r=>r.cursor);
  assert.deepEqual(feed,[r1.cursor,r2.cursor]);
 });
 await test('cross-owner receipts/candidates/allocations/change rows remain invisible after activity',async()=>{
  for(const table of ['receipt','candidate','allocation','change'])assert.equal((await b.query(`SELECT count(*)::text AS n FROM spike.${table} WHERE owner_id<>spike.actor()`)).rows[0].n,'0');
  assert.equal((await scalar(b,'SELECT count(*)::text AS n FROM spike.candidate')).n,'0');
 });
 await test('negative control: sequence IDs alone allow a committed cursor to skip an older uncommitted change',async()=>{
  await admin.query('CREATE TABLE spike.unsafe_cursor_demo(id bigserial PRIMARY KEY,note text)');
  const first=await connect(),second=await connect();await first.query('BEGIN');
  const early=(await first.query("INSERT INTO spike.unsafe_cursor_demo(note) VALUES('commits later') RETURNING id")).rows[0].id;
  const later=(await second.query("INSERT INTO spike.unsafe_cursor_demo(note) VALUES('commits first') RETURNING id")).rows[0].id;
  const checkpoint=(await admin.query('SELECT max(id)::text AS cursor FROM spike.unsafe_cursor_demo')).rows[0].cursor;
  assert.equal(checkpoint,later);await first.query('COMMIT');
  assert.equal((await admin.query('SELECT id FROM spike.unsafe_cursor_demo WHERE id>$1',[checkpoint])).rowCount,0);
  assert.equal((await admin.query('SELECT id FROM spike.unsafe_cursor_demo WHERE id=$1',[early])).rowCount,1);
 });
 const final=await admin.query('SELECT owner_id,cash,cursor FROM spike.vault ORDER BY owner_id');
 const result={status:'PASS',checkedAt:new Date().toISOString(),engine:version,node:process.version,port,bind:'127.0.0.1',cases,finalVaults:final.rows,limitations:['Real PostgreSQL through native packaged binaries; Docker daemon unavailable.','No hosted Supabase, PostgREST, OAuth, email, network/mobile offline transport or cloud recovery validated.','Identity uses distinct PostgreSQL logins; real JWT/session validation remains separate.','Minimal schema and one-obligation allocation only; no complete ledger, application backend or production migrations.','Fault flag and test-only localhost credentials must never become an application API.','Local cluster retained for inspection; server stopped after test.']};
 await fs.writeFile(path.join(root,'results.json'),JSON.stringify(result,null,2));
 console.log(JSON.stringify({status:'PASS',cases:cases.length,results:path.join(root,'results.json')}));
}catch(e){console.error(e);await fs.writeFile(path.join(root,'failure.json'),JSON.stringify({error:String(e),stack:e.stack,cases},null,2));process.exitCode=1;
}finally{
 await Promise.allSettled(clients.map(c=>c.end()));if(started)await cluster.stop();
 await fs.writeFile(path.join(root,'postgres.log'),log.join('\n'));
}
