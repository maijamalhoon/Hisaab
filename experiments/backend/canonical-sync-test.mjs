import EmbeddedPostgres from "embedded-postgres";
import pg from "pg";
import fs from "node:fs/promises";
import path from "node:path";
import { createHash, randomUUID } from "node:crypto";
import { fileURLToPath } from "node:url";
import {
  capture,
  checkpointAge,
  open,
  restore,
  seal,
} from "../../supabase/operations/service_backup.mjs";
import {
  allocateRestoreEpoch,
  archiveLocation,
  inspectArchive,
  runBackup,
} from "../../supabase/operations/recovery_archive.mjs";
import {
  captureChanged,
  recoveryMetadataSql,
} from "../../supabase/operations/incremental_backup.mjs";
import { MemoryStore } from "../../supabase/operations/test/support/memory_archive_store.mjs";
import { RevocationJournal } from "../../supabase/functions/_shared/revocation_journal.mjs";
import {
  endDatabaseOnAbort,
  reconcileDeletions,
} from "../../supabase/operations/recovery_worker.mjs";
import { verifyRestoredService } from "../../supabase/operations/restore_verification.mjs";
const root = path.dirname(fileURLToPath(import.meta.url));
globalThis.self = globalThis;
await import("../../supabase/functions/finance-sync/engine.js");
const engine = (r) =>
  JSON.parse(
    globalThis.hisaabApply(JSON.stringify(
      r.kind
        ? {
          ...r,
          payload: { _currency: r.state?.currency ?? "PKR", ...r.payload },
        }
        : r,
    )),
  );
const seed = engine({}).state;
const log = [], results = [];
const dir = path.join(root, "runtime", `canonical-${Date.now()}`);
const cluster = new EmbeddedPostgres({
  databaseDir: dir,
  user: "test_admin",
  password: "synthetic-only",
  port: 56443,
  persistent: true,
  createPostgresUser: false,
  autoRehydrateSymlinks: true,
  postgresFlags: ["-h", "127.0.0.1"],
  onLog: (m) => log.push(String(m)),
  onError: (m) => log.push(String(m)),
});
let db, started = false, incremental;
const check = async (name, fn) => {
  await fn();
  results.push({ name, status: "PASS" });
  console.log(`PASS ${name}`);
};
const assert = (condition, message) => {
  if (!condition) throw Error(message);
};
const claims = async (owner, session) =>
  db.query("SELECT set_config('request.jwt.claims',$1,false)", [
    JSON.stringify({ sub: owner, session_id: session }),
  ]);
const denied = async (query, args = []) => {
  try {
    await db.query(query, args);
  } catch {
    return;
  }
  throw Error("Expected denial");
};
const commit = async (
  owner,
  session,
  op,
  hash,
  cursor,
  state,
  result = { status: "accepted" },
) =>
  (await db.query(
    "SELECT public.hisaab_sync_commit($1,$2,$3,$4,$5,$6,$7) AS r",
    [owner, session, op, hash, cursor, state, result],
  )).rows[0].r;
try {
  await fs.mkdir(dir, { recursive: true });
  await cluster.initialise();
  await cluster.start();
  started = true;
  db = new pg.Client({
    host: "127.0.0.1",
    port: 56443,
    user: "test_admin",
    password: "synthetic-only",
    database: "postgres",
  });
  await db.connect();
  await db.query(
    `CREATE ROLE anon; CREATE ROLE authenticated; CREATE ROLE service_role BYPASSRLS;
 CREATE SCHEMA auth; CREATE TABLE auth.users(id uuid PRIMARY KEY); CREATE TABLE auth.sessions(id uuid PRIMARY KEY,user_id uuid REFERENCES auth.users(id) ON DELETE CASCADE,not_after timestamptz);
 CREATE FUNCTION auth.uid() RETURNS uuid LANGUAGE sql STABLE AS $$SELECT (nullif(current_setting('request.jwt.claims',true),'')::jsonb->>'sub')::uuid$$;`,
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
  await check("anonymous and direct financial mutation denied", async () => {
    assert(
      !(await db.query(
        "SELECT has_any_column_privilege('authenticated','hisaab.profiles','UPDATE') AS allowed",
      )).rows[0].allowed,
      "legacy column grants removed",
    );
    await db.query("SET ROLE anon");
    await denied("SELECT public.hisaab_sync_read()");
    await db.query("RESET ROLE");
    await claims(owner, session);
    await db.query("SET ROLE authenticated");
    await denied("SELECT public.hisaab_sync_commit($1,$2,$3,$4,0,$5,$6)", [
      owner,
      session,
      "x",
      "a".repeat(64),
      seed,
      { status: "accepted" },
    ]);
    await denied("UPDATE hisaab.sync_spaces SET state=$1", [seed]);
    await denied("SELECT * FROM hisaab.profiles");
    await denied("UPDATE hisaab.profiles SET display_name='bypass'");
    await denied("SELECT * FROM hisaab.deletion_register");
    await denied("SELECT hisaab.actor()");
    await db.query("RESET ROLE");
  });
  await check("live own-session read and cross-account isolation", async () => {
    await claims(owner, session);
    await db.query("SET ROLE authenticated");
    await denied("SELECT public.hisaab_sync_read()");
    await denied("SELECT public.hisaab_service_sync_read($1,$2)", [
      owner,
      session,
    ]);
    await db.query("RESET ROLE");
    await db.query("SET ROLE service_role");
    const a =
      (await db.query("SELECT public.hisaab_service_sync_read($1,$2) AS r", [
        owner,
        session,
      ])).rows[0].r;
    assert(a.cursor === "0", "initial cursor");
    await db.query("RESET ROLE");
    await claims(other, otherSession);
    await db.query("SET ROLE authenticated");
    await denied("SELECT public.hisaab_sync_read()");
    await db.query("RESET ROLE");
    await db.query("SET ROLE service_role");
    const b =
      (await db.query("SELECT public.hisaab_service_sync_read($1,$2) AS r", [
        other,
        otherSession,
      ])).rows[0].r;
    await denied("SELECT public.hisaab_service_sync_read($1,$2)", [
      owner,
      otherSession,
    ]);
    assert(b.state === null, "other state");
    await db.query("RESET ROLE");
  });
  const op = "account_1",
    payload = {
      id: "a",
      name: "Bank",
      kind: "bank",
      amountMinor: "1000000",
      date: "2026-12-01",
    },
    hash = createHash("sha256").update(JSON.stringify(payload)).digest("hex");
  const first = engine({ state: seed, op, kind: "create_account", payload });
  assert(first.status === "accepted", "engine accepts valid opening");
  await check(
    "atomic commit, lost acknowledgment identity and stale cursor",
    async () => {
      await db.query("SET ROLE service_role");
      assert(
        (await commit(owner, session, op, hash, 0, first.state)).status ===
          "accepted",
        "commit",
      );
      assert(
        (await commit(owner, session, op, hash, 0, first.state)).status ===
          "accepted",
        "dedupe",
      );
      assert(
        (await commit(owner, session, "stale", "b".repeat(64), 0, first.state))
          .status === "retry",
        "CAS",
      );
      await denied("SELECT public.hisaab_sync_commit($1,$2,$3,$4,0,$5,$6)", [
        owner,
        session,
        op,
        "c".repeat(64),
        first.state,
        { status: "accepted" },
      ]);
      await db.query("RESET ROLE");
      assert(
        (await db.query(
          "SELECT cursor FROM hisaab.sync_spaces WHERE owner_id=$1",
          [owner],
        )).rows[0].cursor === "1",
        "exact one commit",
      );
    },
  );
  await check(
    "compiled shared engine validates refunds, splits, correction and exact int64",
    async () => {
      let s = first.state;
      const apply = (op, kind, payload) => {
        const r = engine({ state: s, op, kind, payload });
        assert(r.status === "accepted", JSON.stringify(r));
        s = r.state;
      };
      apply("person", "upsert_person", {
        id: "p",
        name: "A",
        relationship: "",
        avatarColorHex: "#A798FF",
        avatarSeed: 1,
        _expected: {},
      });
      apply("profile-avatar", "upsert_profile", {
        name: "Me",
        color: "#A798FF",
        avatarSeed: 6,
        _expected: { profile: 0 },
      });
      assert(
        s.profile.avatarSeed === 6,
        "profile illustration preserved in compiled engine",
      );
      apply("split", "recoverable", {
        accountId: "a",
        personId: "p",
        amountMinor: "120000",
        recoverableMinor: "80000",
        date: "2026-12-02",
        categoryId: "cat_food",
      });
      assert(
        s.accounts[0].balance === "880000" &&
          s.obligations[0].remaining === "80000",
        "split balances",
      );
      assert(s.entries.at(-1).own === "40000", "personal cost");
      apply("refund", "refund", {
        accountId: "a",
        amountMinor: "10000",
        categoryId: "cat_food",
        date: "2026-12-02",
      });
      assert(s.accounts[0].balance === "890000", "refund");
      const sharedDebt = s.obligations[0];
      apply("waiver", "forgive_obligation", {
        obligationId: sharedDebt.id,
        amountMinor: "10000",
        date: "2026-12-02",
        reason: "Agreed waiver",
        _expected: { [`obligation:${sharedDebt.id}`]: sharedDebt.revision },
      });
      assert(
        s.accounts[0].balance === "890000" &&
          s.obligations[0].remaining === "70000",
        "write-off is noncash",
      );
      const duplicateWaiver = engine({
        state: s,
        op: "stale-waiver",
        kind: "forgive_obligation",
        payload: {
          obligationId: sharedDebt.id,
          amountMinor: "10000",
          date: "2026-12-02",
          reason: "Old draft",
          _expected: { [`obligation:${sharedDebt.id}`]: sharedDebt.revision },
        },
      });
      assert(duplicateWaiver.code === "stale_edit", "stale write-off rejected");
      apply("bill-category-source", "create_bill", {
        title: "Rent",
        amountMinor: "50000",
        date: "2026-12-02",
        categoryId: "cat_food",
      });
      const newBill = s.obligations.find((o) =>
        o.id === "bill_bill-category-source"
      );
      apply("bill-category", "edit_bill_category", {
        billId: newBill.id,
        categoryId: "cat_shopping",
        _expected: { [`obligation:${newBill.id}`]: newBill.revision },
      });
      assert(
        s.obligations.find((o) => o.id === newBill.id).category ===
          "cat_shopping",
        "future bill category updated",
      );
      const exact = engine({
        state: seed,
        op: "large",
        kind: "create_account",
        payload: { ...payload, id: "large", amountMinor: "900719925474099301" },
      });
      assert(
        exact.status === "accepted" &&
          exact.state.accounts[0].balance === "900719925474099301",
        "exact amount above JS safe integer",
      );
      const after = engine({
        state: exact.state,
        op: "one",
        kind: "expense",
        payload: { accountId: "large", amountMinor: "1", date: "2026-12-02" },
      });
      assert(
        after.state.accounts[0].balance === "900719925474099300",
        "exact one-unit subtraction",
      );
      const invalid = engine({
        state: s,
        op: "invalid",
        kind: "expense",
        payload: {
          accountId: "a",
          amountMinor: "9223372036854775808",
          date: "2026-12-02",
        },
      });
      assert(invalid.status === "review", "overflow rejected");
      const forged = engine({
        state: s,
        op: "forged",
        kind: "edit_account",
        payload: { id: "a", name: "Bad", archived: true },
      });
      assert(forged.status === "review", "missing stale-edit context denied");
      const category = s.categories.find((c) => c.id === "cat_food");
      apply("archive-food", "edit_category", {
        id: category.id,
        name: category.name,
        archived: true,
        _expected: { "category:cat_food": category.revision },
      });
      const archivedSelection = engine({
        state: s,
        op: "archived-selection",
        kind: "expense",
        payload: {
          accountId: "a",
          amountMinor: "100",
          date: "2026-12-02",
          categoryId: "cat_food",
        },
      });
      assert(
        archivedSelection.code === "category_archived",
        "archived category rejected by compiled engine",
      );
    },
  );
  await check(
    "50 isolated users survive canonical read/commit round trips",
    async () => {
      const begin = performance.now();
      for (let i = 0; i < 50; i++) {
        const u = randomUUID(), sid = randomUUID();
        await db.query("INSERT INTO auth.users VALUES($1)", [u]);
        await db.query("INSERT INTO auth.sessions VALUES($1,$2,null)", [
          sid,
          u,
        ]);
        await claims(u, sid);
        await db.query("SET ROLE authenticated");
        await denied("SELECT public.hisaab_sync_read()");
        await db.query("RESET ROLE");
        await db.query("SET ROLE service_role");
        await db.query("SELECT public.hisaab_service_sync_read($1,$2)", [
          u,
          sid,
        ]);
        await db.query("RESET ROLE");
        const state = engine({
          state: seed,
          op: `pilot_${i}`,
          kind: "create_account",
          payload: { ...payload, id: `a${i}` },
        }).state;
        await db.query("SET ROLE service_role");
        await commit(u, sid, `pilot_${i}`, "a".repeat(64), 0, state);
        await db.query("RESET ROLE");
      }
      const count =
        (await db.query("SELECT count(*)::int n FROM hisaab.sync_spaces"))
          .rows[0].n;
      assert(count === 52, "all users isolated");
      results.push({
        pilotRoundTripMs: Math.round(performance.now() - begin),
        limitation:
          "Local sequential PostgreSQL, not hosted concurrent capacity proof",
      });
    },
  );
  await check(
    "delete immediately revokes all sessions; purge waits 30 days and keeps tombstone",
    async () => {
      await claims(owner, session);
      await db.query("SET ROLE authenticated");
      await denied("SELECT public.hisaab_delete_account()");
      await denied("SELECT public.hisaab_finalize_account_deletion($1,now())", [
        owner,
      ]);
      await db.query("RESET ROLE");
      await db.query("SET ROLE service_role");
      const revokedAt = new Date().toISOString();
      const independentSource = {
        format: "hisaab-service-snapshot",
        version: 1,
        createdAt: revokedAt,
        spaces: [],
        receipts: [],
        revocations: [{ owner_id: owner, revoked_at: revokedAt }],
      };
      let failed = false;
      try {
        await reconcileDeletions(db, {
          ...independentSource,
          revocations: [
            ...independentSource.revocations,
            {
              owner_id: other,
              revoked_at: new Date(Date.now() + 3600000).toISOString(),
            },
          ],
        });
      } catch {
        failed = true;
      }
      assert(failed, "invalid journal finalization rejected atomically");
      await db.query("RESET ROLE");
      assert(
        (await db.query(
          "SELECT count(*)::int n FROM hisaab.sync_spaces WHERE owner_id=$1",
          [owner],
        )).rows[0].n === 1,
        "failed reconciliation preserves earlier owner until retry",
      );
      await db.query("SET ROLE service_role");
      await reconcileDeletions(db, independentSource);
      const deletion = (await db.query(
        "SELECT public.hisaab_finalize_account_deletion($1,$2) r",
        [owner, revokedAt],
      )).rows[0].r;
      const retry = (await db.query(
        "SELECT public.hisaab_finalize_account_deletion($1,$2) r",
        [owner, revokedAt],
      )).rows[0].r;
      assert(deletion.purgeDue === retry.purgeDue, "idempotent deadline");
      await db.query("RESET ROLE");
      await db.query("SET ROLE authenticated");
      assert(deletion.status === "deleting", "deletion request");
      await denied("SELECT public.hisaab_sync_read()");
      await db.query("RESET ROLE");
      assert(
        (await db.query(
          "SELECT count(*)::int n FROM auth.sessions WHERE user_id=$1",
          [owner],
        )).rows[0].n === 0,
        "revoked",
      );
      await db.query("SET ROLE service_role");
      assert(
        (await db.query("SELECT hisaab.purge_deleted_accounts() n")).rows[0]
          .n === 0,
        "not early",
      );
      await db.query("RESET ROLE");
      await db.query(
        "UPDATE hisaab.deletion_register SET purge_due_at=now()-interval '1 second' WHERE owner_id=$1",
        [owner],
      );
      await db.query("SET ROLE service_role");
      assert(
        (await db.query("SELECT hisaab.purge_deleted_accounts() n")).rows[0]
          .n === 1,
        "purge",
      );
      await db.query("RESET ROLE");
      assert(
        (await db.query(
          "SELECT count(*)::int n FROM hisaab.sync_spaces WHERE owner_id=$1",
          [owner],
        )).rows[0].n === 0,
        "data purged",
      );
      assert(
        (await db.query(
          "SELECT purged_at FROM hisaab.deletion_register WHERE owner_id=$1",
          [owner],
        )).rows[0].purged_at !== null,
        "tombstone",
      );
    },
  );
  await check(
    "expired, mismatched and revoked sessions fail even with a valid user ID",
    async () => {
      await claims(other, session);
      await db.query("SET ROLE service_role");
      await denied("SELECT public.hisaab_service_sync_read($1,$2)", [
        other,
        session,
      ]);
      await denied("SELECT public.hisaab_service_sync_read($1,$2)", [
        owner,
        session,
      ]);
      await db.query("RESET ROLE");
      await db.query(
        "UPDATE auth.sessions SET not_after=now()-interval '1 second' WHERE id=$1",
        [otherSession],
      );
      await claims(other, otherSession);
      await db.query("SET ROLE service_role");
      await denied("SELECT public.hisaab_service_sync_read($1,$2)", [
        other,
        otherSession,
      ]);
      await db.query("RESET ROLE");
    },
  );
  await check(
    "encrypted independent snapshot restores exact projections and receipts with revocations applied",
    async () => {
      const snapshot = await capture(db),
        key = "7a".repeat(32),
        encrypted = seal(snapshot, key);
      const decoded = open(encrypted, key);
      assert(checkpointAge(decoded) < 3600000, "actual checkpoint age");
      let rejected = false;
      try {
        open(encrypted, "8b".repeat(32));
      } catch {
        rejected = true;
      }
      assert(rejected, "wrong key");
      const changed = Buffer.from(encrypted);
      changed[changed.length - 1] ^= 1;
      rejected = false;
      try {
        open(changed, key);
      } catch {
        rejected = true;
      }
      assert(rejected, "tamper");
      const revocations = [...snapshot.revocations, {
        owner_id: other,
        revoked_at: new Date().toISOString(),
        purge_due_at: new Date(Date.now() + 30 * 86400000).toISOString(),
        purged_at: null,
      }];
      const rejectsRestore = async (candidate, options) => {
        let failed = false;
        try {
          await restore(db, candidate, options);
        } catch {
          failed = true;
        }
        assert(failed, "unsafe restore rejected");
      };
      await rejectsRestore(decoded, {
        currentRevocations: revocations,
        restoreEpoch: 7,
      });
      await db.query("TRUNCATE hisaab.sync_spaces CASCADE");
      await rejectsRestore(decoded, { currentRevocations: revocations });
      await rejectsRestore(decoded, {
        currentRevocations: revocations,
        restoreEpoch: 1,
      });
      await rejectsRestore({
        ...decoded,
        createdAt: new Date(Date.now() + 120000).toISOString(),
      }, {
        currentRevocations: revocations,
        restoreEpoch: 7,
        allowStale: true,
      });
      await rejectsRestore({
        ...decoded,
        createdAt: new Date(Date.now() - 3600001).toISOString(),
      }, { currentRevocations: revocations, restoreEpoch: 7 });
      const missingIdentity = structuredClone(decoded);
      missingIdentity.spaces.at(-1).owner_id = randomUUID();
      await rejectsRestore(missingIdentity, {
        currentRevocations: revocations,
        restoreEpoch: 7,
      });
      assert(
        (await db.query("SELECT count(*)::int n FROM hisaab.sync_spaces"))
          .rows[0].n === 0,
        "failed identity restore rolls back earlier inserts",
      );
      const begin = performance.now(),
        result = await restore(db, decoded, {
          currentRevocations: revocations,
          restoreEpoch: 7,
        });
      assert(result.restoredUsers === 50, "revoked owner excluded");
      const proof = await verifyRestoredService(db, decoded, {
        currentRevocations: revocations,
        restoreEpoch: 7,
        existingRevocations: snapshot.revocations,
      });
      assert(
        proof.restoredOwners === 50 && proof.receiptsMatch,
        "independent exact restore readback",
      );
      const readbackOwner = (await db.query(
        "SELECT owner_id,state FROM hisaab.sync_spaces ORDER BY owner_id LIMIT 1",
      )).rows[0];
      await db.query(
        "UPDATE hisaab.sync_spaces SET state=jsonb_set(state,'{profile,name}','\"corrupt restore\"') WHERE owner_id=$1",
        [readbackOwner.owner_id],
      );
      let mismatchRejected = false;
      try {
        await verifyRestoredService(db, decoded, {
          currentRevocations: revocations,
          restoreEpoch: 7,
        });
      } catch {
        mismatchRejected = true;
      } finally {
        await db.query(
          "UPDATE hisaab.sync_spaces SET state=$2 WHERE owner_id=$1",
          [readbackOwner.owner_id, readbackOwner.state],
        );
      }
      assert(mismatchRejected, "restore readback rejects changed projection");
      const readbackReceipt = (await db.query(
        "SELECT owner_id,op_id,payload_hash FROM hisaab.sync_receipts ORDER BY owner_id,op_id LIMIT 1",
      )).rows[0];
      assert(readbackReceipt, "nonempty receipt readback fixture");
      await db.query("UPDATE hisaab.sync_receipts SET payload_hash=$3 WHERE owner_id=$1 AND op_id=$2", [
        readbackReceipt.owner_id, readbackReceipt.op_id,
        readbackReceipt.payload_hash === "f".repeat(64) ? "a".repeat(64) : "f".repeat(64),
      ]);
      mismatchRejected = false;
      try {
        await verifyRestoredService(db, decoded, { currentRevocations: revocations, restoreEpoch: 7 });
      } catch { mismatchRejected = true; }
      finally {
        await db.query("UPDATE hisaab.sync_receipts SET payload_hash=$3 WHERE owner_id=$1 AND op_id=$2", [
          readbackReceipt.owner_id, readbackReceipt.op_id, readbackReceipt.payload_hash,
        ]);
      }
      assert(mismatchRejected, "restore readback rejects changed receipt hash");
      const actual = (await db.query(
        "SELECT owner_id,state,cursor,restore_epoch FROM hisaab.sync_spaces",
      )).rows;
      for (const row of actual) {
        const old = snapshot.spaces.find((s) => s.owner_id === row.owner_id);
        assert(
          JSON.stringify(old.state) === JSON.stringify(row.state),
          "exact projection",
        );
        assert(
          Number(row.restore_epoch) === 7,
          "epoch",
        );
      }
      assert(
        (await db.query("SELECT count(*)::int n FROM auth.sessions")).rows[0]
          .n === 0,
        "no restored sessions",
      );
      results.push({
        restoreDurationMs: Math.round(performance.now() - begin),
        checkpoint: snapshot.createdAt,
        archiveBytes: encrypted.length,
        rawSnapshotBytes: Buffer.byteLength(JSON.stringify(snapshot)),
        estimatedThirtyDayUploadBytesAt15Minutes: encrypted.length * 96 * 30,
        estimatedThirtyDayDatabasePayloadBytesAt15Minutes:
          Buffer.byteLength(JSON.stringify(snapshot)) * 96 * 30,
        capacityLimitation:
          "Synthetic sparse data; excludes SQL/protocol overhead, storage readback, normal sync, photos at pilot scale and retries. Compression occurs after the database query.",
        recoveryNegativeControls: [
          "occupied target",
          "missing/stale epoch",
          "future/stale checkpoint",
          "unmapped identity rollback",
          "tamper",
          "wrong key",
        ],
        limitation:
          "Local synthetic recovery; off-site scheduler/retention and hosted identity restoration require a deployed drill.",
      });
    },
  );
  await check(
    "changed-owner backups capture receipt-only review and a consistent concurrent-write snapshot",
    async () => {
      const store = new MemoryStore(),
        key = "7a".repeat(32),
        recoveryId = "pg-changed-backup";
      let clock = Date.now(), protocolBytes = 0;
      const countBytes = (bytes) => protocolBytes += bytes.length;
      db.connection.stream.on("data", countBytes);
      const backup = () =>
        runBackup({ db, store, key, recoveryId, clock: () => clock });
      try {
        const initial = await backup();
        assert(initial.changedOwners === 50, "initial 50-owner baseline");
        clock = Math.max(Date.now(), clock + 1);
        const start = protocolBytes,
          unchanged = await backup(),
          unchangedProtocolBytes = protocolBytes - start;
        assert(
          unchanged.changedOwners === 0 && unchanged.reusedOwners === 50,
          "unchanged owners reused",
        );
        const selected = (await db.query(
          "SELECT * FROM hisaab.sync_spaces ORDER BY owner_id LIMIT 1",
        )).rows[0];
        const sid = randomUUID();
        await db.query("INSERT INTO auth.sessions VALUES($1,$2,null)", [
          sid,
          selected.owner_id,
        ]);
        await db.query("SET ROLE service_role");
        const review = await commit(
          selected.owner_id,
          sid,
          "incremental_review",
          "c".repeat(64),
          selected.cursor,
          null,
          { status: "review", reason: "Synthetic conflict" },
        );
        await db.query("RESET ROLE");
        assert(
          review.status === "review",
          "review receipt committed without state change",
        );
        clock = Math.max(Date.now(), clock + 1);
        const reviewed = await backup();
        assert(reviewed.changedOwners === 1, "receipt-only change captured");
        const head = open(
          (await store.get(archiveLocation(recoveryId).head)).bytes,
          key,
        );
        const manifest =
          open((await store.get(head.objectKey)).bytes, key).manifest;
        const aged = {
          ...manifest,
          owners: manifest.owners.map((ref) => ({
            ...ref,
            capturedAt: new Date(clock - 7 * 86400000).toISOString(),
          })),
        };
        const secondary = new pg.Client({
          host: "127.0.0.1",
          port: 56443,
          user: "test_admin",
          password: "synthetic-only",
          database: "postgres",
        });
        await secondary.connect();
        try {
          const updated = engine({
            state: selected.state,
            op: "during_capture",
            kind: "income",
            payload: {
              accountId: selected.state.accounts[0].id,
              amountMinor: "1000",
              date: "2026-12-02",
            },
          });
          assert(
            updated.status === "accepted",
            "concurrent financial command valid",
          );
          let concurrent = false;
          const delta = await captureChanged(
            {
              query: async (sql, args) => {
                const result = await db.query(sql, args);
                if (sql === recoveryMetadataSql) {
                  await secondary.query("SET ROLE service_role");
                  const outcome = (await secondary.query(
                    "SELECT public.hisaab_sync_commit($1,$2,$3,$4,$5,$6,$7) AS r",
                    [
                      selected.owner_id,
                      sid,
                      "during_capture",
                      "d".repeat(64),
                      selected.cursor,
                      updated.state,
                      { status: "accepted" },
                    ],
                  )).rows[0].r;
                  assert(
                    outcome.status === "accepted",
                    "second connection committed during capture",
                  );
                  concurrent = true;
                }
                return result;
              },
            },
            aged,
            clock,
          );
          assert(concurrent, "concurrent transaction exercised");
          const frozen = delta.spaces.find((row) =>
            row.owner_id === selected.owner_id
          );
          assert(
            frozen.cursor === selected.cursor &&
              JSON.stringify(frozen.state) === JSON.stringify(selected.state),
            "payload stays on metadata transaction snapshot",
          );
          assert(
            delta.receipts.filter((r) => r.owner_id === selected.owner_id)
              .length === 2,
            "receipt snapshot consistent",
          );
        } finally {
          await secondary.end();
        }
        clock = Math.max(Date.now(), clock + 1);
        assert(
          (await backup()).changedOwners === 1,
          "next checkpoint captures concurrent commit",
        );
        const assembled = (await inspectArchive({
          store,
          key,
          recoveryId,
          full: true,
          now: clock,
        })).snapshot;
        const full = await capture(db);
        for (const row of full.spaces) {
          const recovered = assembled.spaces.find((s) =>
            s.owner_id === row.owner_id
          );
          assert(
            JSON.stringify(recovered.state) === JSON.stringify(row.state),
            "composed exact projection",
          );
        }
        assert(
          assembled.receipts.length === full.receipts.length,
          "complete accepted and review receipts",
        );
        const target = assembled.spaces.find((s) =>
          s.owner_id === selected.owner_id
        );
        assert(
          BigInt(target.cursor) === BigInt(selected.cursor) + 1n,
          "consistent later cursor",
        );
        incremental = { store, key, recoveryId, snapshot: assembled };
        results.push({
          incrementalCapture: {
            unchangedProtocolBytes,
            unchangedOwners: 50,
            changedOwnerAfterReview: 1,
            concurrency:
              "separate PostgreSQL connection committed after metadata read",
          },
        });
      } finally {
        db.connection.stream.removeListener("data", countBytes);
      }
    },
  );
  await check(
    "segmented checkpoint restores exact history and receipts with independent revocation and fresh epoch",
    async () => {
      const { store, key, recoveryId, snapshot } = incremental;
      const journalStore = new MemoryStore(),
        journal = new RevocationJournal({
          store: journalStore,
          key: "9a".repeat(32),
          recoveryId,
        });
      await journal.initialize();
      const removed = snapshot.spaces[0].owner_id;
      await journal.revoke(removed);
      const latest = await journal.export();
      const epoch = await allocateRestoreEpoch({
        store,
        key,
        recoveryId,
        snapshot,
      });
      await db.query("TRUNCATE hisaab.sync_spaces CASCADE");
      const actual = await restore(db, snapshot, {
        currentRevocations: latest.revocations,
        restoreEpoch: epoch,
      });
      assert(
        actual.restoredUsers === 49,
        "independently revoked owner excluded",
      );
      const restored = await capture(db);
      assert(
        restored.spaces.length === 49 &&
          !restored.spaces.some((s) => s.owner_id === removed),
        "deleted owner cannot return",
      );
      for (const row of restored.spaces) {
        const original = snapshot.spaces.find((s) =>
          s.owner_id === row.owner_id
        );
        assert(
          row.restore_epoch === epoch &&
            JSON.stringify(original.state) === JSON.stringify(row.state),
          "exact financial state with fresh epoch",
        );
      }
      const expected = snapshot.receipts.filter((r) => r.owner_id !== removed);
      assert(
        restored.receipts.length === expected.length,
        "every surviving receipt restored",
      );
      for (const row of restored.receipts) {
        const original = expected.find((r) =>
          r.owner_id === row.owner_id && r.op_id === row.op_id
        );
        assert(
          original?.payload_hash === row.payload_hash &&
            JSON.stringify(original.result) === JSON.stringify(row.result),
          "exact operation identity/result",
        );
      }
      assert(
        (await db.query("SELECT count(*)::int n FROM auth.sessions")).rows[0]
          .n === 0,
        "sessions not revived",
      );
    },
  );
  await check("recovery cancellation disconnects a running PostgreSQL query and rolls back its transaction", async () => {
    await db.query("CREATE TABLE public.hisaab_abort_probe (value integer)");
    const client = new pg.Client({ host: "127.0.0.1", port: 56443, user: "test_admin",
      password: "synthetic-only", database: "postgres", application_name: "hisaab-abort-contract" });
    const controller = new AbortController();
    await client.connect();
    const detach = endDatabaseOnAbort(client, controller.signal);
    let rejected = false;
    const running = client.query("BEGIN; INSERT INTO public.hisaab_abort_probe VALUES (1); SELECT pg_sleep(15)")
      .catch(() => { rejected = true; });
    try {
      let active = false;
      for (let i = 0; i < 50; i++) {
        const state = await db.query("SELECT count(*)::int n FROM pg_stat_activity WHERE application_name = 'hisaab-abort-contract' AND wait_event = 'PgSleep'");
        if (state.rows[0].n === 1) { active = true; break; }
        await new Promise(resolve => setTimeout(resolve, 20));
      }
      assert(active, "query reached real server sleep");
      const start = Date.now();
      controller.abort();
      await running;
      assert(rejected && Date.now() - start < 2000, "active query was interrupted promptly");
      assert((await db.query("SELECT count(*)::int n FROM public.hisaab_abort_probe")).rows[0].n === 0,
        "interrupted transaction rolled back");
    } finally {
      detach(); await client.end(); await db.query("DROP TABLE public.hisaab_abort_probe");
    }
  });
  await fs.writeFile(
    path.join(root, "../../docs/feasibility/canonical-sync-results.json"),
    JSON.stringify(
      {
        checkedAt: new Date().toISOString(),
        results,
        limitations: [
          "Synthetic local PostgreSQL/auth tables. Hosted Edge transport, real JWT/provider delivery, two physical phones, service restore timing and backup retention remain separate gates.",
        ],
      },
      null,
      2,
    ) + "\n",
  );
} catch (e) {
  console.error(e);
  process.exitCode = 1;
} finally {
  await db?.end();
  if (started) await cluster.stop();
  await fs.writeFile(path.join(dir, "test.log"), log.join("\n")).catch(
    () => {},
  );
}
