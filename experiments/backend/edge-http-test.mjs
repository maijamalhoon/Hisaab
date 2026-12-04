// Exercises the real Deno handler and shared engine against real PostgreSQL.
// Auth/PostgREST HTTP adapters use synthetic identities; this does not verify
// hosted JWT signatures, real email delivery or provider configuration.
import EmbeddedPostgres from "embedded-postgres";
import { RevocationJournal } from "../../supabase/functions/_shared/revocation_journal.mjs";
import pg from "pg";
import fs from "node:fs/promises";
import path from "node:path";
import http from "node:http";
import net from "node:net";
import { spawn } from "node:child_process";
import { createHash, randomUUID } from "node:crypto";
import { fileURLToPath } from "node:url";
import { admission } from "../../supabase/functions/finance-sync/admission.ts";
const root = path.dirname(fileURLToPath(import.meta.url)),
  repo = path.resolve(root, "../..");
const runtime = path.join(root, "runtime", `edge-http-${Date.now()}`),
  messages = [],
  results = [];
const config = {
  host: "127.0.0.1",
  port: 56444,
  user: "edge_test",
  password: "synthetic-only",
  database: "postgres",
};
const cluster = new EmbeddedPostgres({
  databaseDir: runtime,
  user: config.user,
  password: config.password,
  port: config.port,
  persistent: true,
  createPostgresUser: false,
  autoRehydrateSymlinks: true,
  postgresFlags: ["-h", "127.0.0.1"],
  onLog: (m) => messages.push(String(m)),
  onError: (m) => messages.push(String(m)),
});
let admin, pool, adapter, worker, started = false;
const tokens = new Map(), owner = randomUUID(), session = randomUUID();
const migrationOwner = randomUUID(), migrationSession = randomUUID();
const journalObjects = new Map();
let journalDown = false, journalWriteFail = false, finalizeFailOnce = false;
const token =
  Buffer.from(JSON.stringify({ alg: "HS256", typ: "JWT" })).toString(
    "base64url",
  ) + "." +
  Buffer.from(
    JSON.stringify({
      sub: owner,
      session_id: session,
      role: "authenticated",
      aud: "authenticated",
      exp: Math.floor(Date.now() / 1000) + 3600,
    }),
  ).toString("base64url") + ".synthetic";
tokens.set(token, { owner, session });
const assert = (ok, message) => {
  if (!ok) throw Error(message);
};
const check = async (name, fn) => {
  await fn();
  results.push({ name, status: "PASS" });
  console.log(`PASS ${name}`);
};
const request = async (body, bearer = token) => {
  const response = await fetch("http://127.0.0.1:8000", {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      ...(bearer ? { Authorization: `Bearer ${bearer}` } : {}),
    },
    body: JSON.stringify(body),
  });
  return { status: response.status, body: await response.json() };
};
try {
  await new Promise((resolve, reject) => {
    const probe = net.createServer();
    probe.once("error", reject);
    probe.listen(8000, "127.0.0.1", () => probe.close(resolve));
  });
  await fs.mkdir(runtime, { recursive: true });
  await cluster.initialise();
  await cluster.start();
  started = true;
  admin = new pg.Client(config);
  await admin.connect();
  await admin.query(
    `CREATE ROLE anon;CREATE ROLE authenticated;CREATE ROLE service_role BYPASSRLS;
 CREATE SCHEMA auth;CREATE TABLE auth.users(id uuid PRIMARY KEY);CREATE TABLE auth.sessions(id uuid PRIMARY KEY,user_id uuid REFERENCES auth.users(id) ON DELETE CASCADE,not_after timestamptz);
 CREATE FUNCTION auth.uid() RETURNS uuid LANGUAGE sql STABLE AS $$SELECT (nullif(current_setting('request.jwt.claims',true),'')::jsonb->>'sub')::uuid$$;`,
  );
  for (
    const file of (await fs.readdir(path.join(repo, "supabase/migrations")))
      .filter((f) => f.endsWith(".sql")).sort()
  ) {
    await admin.query(
      await fs.readFile(path.join(repo, "supabase/migrations", file), "utf8"),
    );
  }
  await admin.query("INSERT INTO auth.users VALUES($1)", [owner]);
  await admin.query("INSERT INTO auth.sessions VALUES($1,$2,null)", [
    session,
    owner,
  ]);
  pool = new pg.Pool({ ...config, max: 8 });
  adapter = http.createServer(async (req, res) => {
    const parsed = new URL(req.url, "http://localhost");
    if (parsed.pathname.startsWith("/journal-bucket")) {
      const fail = (code, status = 503) => {
        res.writeHead(status, { "Content-Type": "application/xml" });
        res.end(`<Error><Code>${code}</Code></Error>`);
      };
      if (journalDown) return fail("ServiceUnavailable");
      if (parsed.searchParams.has("versioning")) {
        res.end(
          '<VersioningConfiguration xmlns="http://s3.amazonaws.com/doc/2006-03-01/"/>',
        );
        return;
      }
      const key = decodeURIComponent(
        parsed.pathname.slice("/journal-bucket/".length),
      );
      if (req.method === "PUT") {
        if (journalWriteFail) return fail("ServiceUnavailable");
        if (journalObjects.has(key)) return fail("PreconditionFailed", 412);
        const chunks = [];
        for await (const chunk of req) chunks.push(chunk);
        const bytes = Buffer.concat(chunks);
        journalObjects.set(key, bytes);
        res.writeHead(200, {
          ETag: '"' + createHash("md5").update(bytes).digest("hex") + '"',
        });
        res.end();
        return;
      }
      const bytes = journalObjects.get(key);
      if (!bytes) return fail("NoSuchKey", 404);
      res.writeHead(200, {
        "Content-Length": bytes.length,
        ETag: '"synthetic"',
      });
      res.end(bytes);
      return;
    }
    const answer = (status, data) => {
      res.writeHead(status, { "Content-Type": "application/json" });
      res.end(JSON.stringify(data));
    };
    const bearer = (req.headers.authorization ?? "").replace(/^Bearer /, ""),
      identity = tokens.get(bearer);
    if (req.url === "/auth/v1/user") {
      return identity
        ? answer(200, {
          id: identity.owner,
          aud: "authenticated",
          role: "authenticated",
          email: "synthetic@example.invalid",
          app_metadata: {},
          user_metadata: {},
          created_at: new Date().toISOString(),
        })
        : answer(401, { message: "Invalid synthetic token" });
    }
    let client;
    try {
      const chunks = [];
      for await (const chunk of req) chunks.push(chunk);
      const body = JSON.parse(Buffer.concat(chunks).toString() || "{}");
      client = await pool.connect();
      await client.query("BEGIN");
      if (bearer === "synthetic-service") {
        await client.query("SET LOCAL ROLE service_role");
      } else if (identity) {
        await client.query("SELECT set_config('request.jwt.claims',$1,true)", [
          JSON.stringify({ sub: identity.owner, session_id: identity.session }),
        ]);
        await client.query("SET LOCAL ROLE authenticated");
      } else throw Object.assign(Error("Unauthorized"), { code: "42501" });
      let result;
      if (req.url === "/rest/v1/rpc/hisaab_service_sync_read") {
        result = await client.query(
          "SELECT public.hisaab_service_sync_read($1,$2,$3,$4) r",
          [
            body.p_owner,
            body.p_session,
            body.p_after ?? null,
            body.p_epoch ?? null,
          ],
        );
      } else if (req.url === "/rest/v1/rpc/hisaab_service_compute_read") {
        result = await client.query(
          "SELECT public.hisaab_service_compute_read($1,$2) r",
          [body.p_owner, body.p_session],
        );
      } else if (req.url === "/rest/v1/rpc/hisaab_service_wire_read") {
        result = await client.query(
          "SELECT public.hisaab_service_wire_read($1,$2,$3,$4,$5) r",
          [
            body.p_owner,
            body.p_session,
            body.p_after ?? null,
            body.p_epoch ?? null,
            body.p_tag ?? null,
          ],
        );
      } else if (req.url === "/rest/v1/rpc/hisaab_service_photo_read") {
        result = await client.query(
          "SELECT public.hisaab_service_photo_read($1,$2,$3) r",
          [body.p_owner, body.p_session, JSON.stringify(body.p_versions)],
        );
      } else if (req.url === "/rest/v1/rpc/hisaab_wire_commit") {
        result = await client.query(
          "SELECT public.hisaab_wire_commit($1,$2,$3,$4,$5,$6,$7,$8,$9) r",
          [
            body.p_owner,
            body.p_session,
            body.p_op,
            body.p_hash,
            body.p_expected,
            body.p_state,
            body.p_result,
            body.p_kind,
            body.p_payload,
          ],
        );
      } else if (req.url === "/rest/v1/rpc/hisaab_sync_commit") {
        result = await client.query(
          "SELECT public.hisaab_sync_commit($1,$2,$3,$4,$5,$6,$7) r",
          [
            body.p_owner,
            body.p_session,
            body.p_op,
            body.p_hash,
            body.p_expected,
            body.p_state,
            body.p_result,
          ],
        );
      } else if (req.url === "/rest/v1/rpc/hisaab_migrate_device") {
        result = await client.query(
          "SELECT public.hisaab_migrate_device($1,$2,$3,$4,$5,$6,$7) r",
          [
            body.p_owner,
            body.p_session,
            body.p_batch,
            body.p_hash,
            body.p_epoch,
            body.p_state == null ? null : JSON.stringify(body.p_state),
            body.p_receipts == null ? null : JSON.stringify(body.p_receipts),
          ],
        );
      } else if (req.url === "/rest/v1/rpc/hisaab_finalize_account_deletion") {
        if (finalizeFailOnce) {
          finalizeFailOnce = false;
          throw Error("Interrupted finalize");
        }
        result = await client.query(
          "SELECT public.hisaab_finalize_account_deletion($1,$2) r",
          [body.p_owner, body.p_revoked_at],
        );
      } else throw Error("Unexpected RPC path");
      await client.query("COMMIT");
      answer(200, result.rows[0].r);
    } catch (e) {
      await client?.query("ROLLBACK");
      answer(e.code === "42501" ? 401 : 400, {
        code: e.code ?? "test_error",
        message: "Synthetic adapter request denied",
        details: null,
        hint: null,
      });
    } finally {
      client?.release();
    }
  });
  await new Promise((resolve) => adapter.listen(0, "127.0.0.1", resolve));
  const port = adapter.address().port;
  const provisionedJournal = new RevocationJournal({
    key: "9a".repeat(32),
    recoveryId: "test-service",
    store: {
      async assertSafeStorage() {},
      async get(k) {
        const bytes = journalObjects.get(k);
        return bytes ? { bytes } : null;
      },
      async put(k, bytes) {
        journalObjects.set(k, bytes);
      },
      async *list() {},
    },
  });
  await provisionedJournal.initialize();
  const deno = process.env.DENO_BIN ?? "deno";
  worker = spawn(deno, [
    "run",
    "--allow-env",
    "--allow-net=127.0.0.1",
    "--no-check",
    "--lock=" + path.join(repo, "supabase/functions/finance-sync/deno.lock"),
    "--frozen-lockfile",
    path.join(repo, "supabase/functions/finance-sync/index.ts"),
  ], {
    cwd: repo,
    windowsHide: true,
    env: {
      ...process.env,
      HISAAB_BIND_ADDRESS: "127.0.0.1",
      HISAAB_SYNC_READY: "true",
      HISAAB_SYNC_OWNERS: JSON.stringify([owner, migrationOwner]),
      HISAAB_SYNC_PILOT_LIMIT: "10",
      SUPABASE_URL: `http://127.0.0.1:${port}`,
      SUPABASE_SERVICE_ROLE_KEY: "synthetic-service",
      SUPABASE_ANON_KEY: "synthetic-anon",
      HISAAB_RECOVERY_ID: "test-service",
      HISAAB_REVOCATION_KEY: "9a".repeat(32),
      HISAAB_JOURNAL_BUCKET: "journal-bucket",
      HISAAB_JOURNAL_REGION: "us-east-1",
      HISAAB_JOURNAL_ENDPOINT: `http://127.0.0.1:${port}`,
      HISAAB_JOURNAL_ACCESS_KEY_ID: "synthetic-id",
      HISAAB_JOURNAL_SECRET_ACCESS_KEY: "synthetic-secret",
    },
    stdio: ["ignore", "pipe", "pipe"],
  });
  worker.stdout.on("data", (d) => messages.push(String(d)));
  worker.stderr.on("data", (d) => messages.push(String(d)));
  let ready = false;
  for (let i = 0; i < 120; i++) {
    if (worker.exitCode !== null) break;
    try {
      ready = (await request({}, null)).status === 401;
      if (ready) break;
    } catch {}
    await new Promise((resolve) => setTimeout(resolve, 250));
  }
  if (!ready) {
    throw Error("Deno worker did not start: " + messages.slice(-8).join(""));
  }
  await check(
    "financial admission defaults closed and only explicitly approved pilot UUIDs can proceed",
    async () => {
      assert(
        admission(undefined, undefined, undefined, owner) === "sync_not_ready",
        "default closed",
      );
      const list = JSON.stringify([owner, migrationOwner]);
      assert(
        admission("false", list, "10", owner) === "sync_not_ready",
        "identity readiness does not enable finance",
      );
      assert(
        admission("true", list, "10", owner) === "ready",
        "explicit owner",
      );
      assert(
        admission("true", "not-json", "10", owner) === "sync_not_ready",
        "corrupt settings",
      );
      assert(
        admission("true", JSON.stringify([owner, owner]), "10", owner) ===
          "sync_not_ready",
        "duplicates",
      );
      assert(
        admission(
          "true",
          JSON.stringify(Array.from({ length: 11 }, () => randomUUID())),
          "10",
          owner,
        ) === "sync_not_ready",
        "pilot cap",
      );
      assert(
        admission("true", list, "11", owner) === "sync_not_ready",
        "unknown limit",
      );
      assert(
        admission("true", list, "50", owner) === "ready",
        "expansion is an explicit separate setting",
      );
      const id = randomUUID(), sid = randomUUID();
      const bearer = token.split(".")[0] + "." +
        Buffer.from(
          JSON.stringify({
            sub: id,
            session_id: sid,
            role: "authenticated",
            aud: "authenticated",
            exp: Math.floor(Date.now() / 1000) + 3600,
          }),
        ).toString("base64url") + ".synthetic";
      tokens.set(bearer, { owner: id, session: sid });
      const denied = await request({ action: "pull" }, bearer);
      assert(
        denied.status === 403 && denied.body.code === "pilot_access",
        "real handler rejects unadmitted identity before SQL access",
      );
    },
  );
  const submit = (op, kind, payload, epoch = 1) =>
    request({
      action: "submit",
      op,
      kind,
      payload: { _currency: "PKR", ...payload },
      epoch,
    });
  await check(
    "actual Deno bootstrap, command receipt and duplicate acknowledgment",
    async () => {
      const marker = journalObjects.get(provisionedJournal.marker);
      journalObjects.delete(provisionedJournal.marker);
      assert(
        (await request({ action: "pull" })).status === 503,
        "missing journal identity fails closed",
      );
      journalObjects.set(provisionedJournal.marker, new Uint8Array([1, 2, 3]));
      assert(
        (await request({ action: "pull" })).status === 503,
        "corrupt journal identity fails closed",
      );
      journalObjects.set(provisionedJournal.marker, marker);
      const before = await request({ action: "pull" });
      assert(
        before.status === 200 && before.body.state.currency === "PKR",
        "bootstrap " + JSON.stringify(before),
      );
      const payload = {
        id: "bank",
        name: "Bank",
        kind: "bank",
        amountMinor: "100000",
        date: "2026-12-01",
        _expected: {},
      };
      const a = await submit("open", "create_account", payload),
        b = await submit("open", "create_account", payload);
      assert(
        a.body.status === "accepted" && b.body.status === "accepted",
        "same identity accepted once",
      );
      const after = await request({ action: "pull" });
      assert(
        after.body.cursor === "1" &&
          after.body.state.accounts[0].balance === "100000",
        "no duplicate",
      );
    },
  );
  await check(
    "concurrent device commands survive server CAS retry and canonical pull",
    async () => {
      const [a, b] = await Promise.all([
        submit("expense_a", "expense", {
          accountId: "bank",
          amountMinor: "10000",
          date: "2026-12-02",
        }),
        submit("expense_b", "expense", {
          accountId: "bank",
          amountMinor: "20000",
          date: "2026-12-02",
        }),
      ]);
      assert(
        a.body.status === "accepted" && b.body.status === "accepted",
        "both accepted",
      );
      const state = (await request({ action: "pull" })).body;
      assert(
        state.ownerId === owner,
        "accepted projection is bound to the verified owner",
      );
      assert(
        state.cursor === "3" && state.state.accounts[0].balance === "70000",
        "both movements preserved",
      );
      const same = await request({ action: "pull", after: "3", epoch: 1 });
      assert(
        same.body.unchanged === true && same.body.state === null,
        "unchanged poll omits projection",
      );
    },
  );
  await check(
    "stale edits, invalid money and restored epochs never silently post",
    async () => {
      const stale = await submit("stale", "edit_account", {
        id: "bank",
        name: "Stale",
        archived: true,
        _expected: { "account:bank": 1 },
      });
      assert(stale.body.status === "review", "stale review");
      const invalid = await submit("invalid", "expense", {
        accountId: "bank",
        amountMinor: "1.2",
        date: "2026-12-02",
      });
      assert(
        invalid.body.status === "review",
        "fractional minor units rejected",
      );
      const wrongCurrency = await submit("wrong-currency", "income", {
        accountId: "bank",
        amountMinor: "50000",
        date: "2026-12-02",
        _currency: "USD",
      });
      assert(
        wrongCurrency.body.status === "review",
        "currency mismatch reviewed",
      );
      const missingCurrency = await request({
        action: "submit",
        op: "missing-currency",
        kind: "income",
        epoch: 1,
        payload: {
          accountId: "bank",
          amountMinor: "50000",
          date: "2026-12-02",
        },
      });
      assert(
        missingCurrency.body.status === "review",
        "missing currency reviewed",
      );
      const epoch = await submit("epoch", "income", {
        accountId: "bank",
        amountMinor: "1",
        date: "2026-12-02",
      }, 2);
      assert(epoch.body.status === "restore_review", "epoch barrier");
      assert(
        (await request({ action: "pull" })).body.cursor === "3",
        "reviews did not post money",
      );
    },
  );
  await check(
    "Deno v2 pulls send exact deltas and private photos stay behind the live journal gate",
    async () => {
      const photo =
        "data:image;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jCioAAAAASUVORK5CYII=";
      const added = await submit("wire-photo", "upsert_person", {
        id: "wire-person",
        name: "Friend",
        relationship: "Friend",
        avatarColorHex: "#A798FF",
        avatarSeed: 0,
        photo,
        _expected: {},
      });
      assert(
        added.body.status === "accepted",
        "photo accepted through shared engine",
      );
      const full = await request({ action: "pull", wireVersion: 2 });
      assert(
        full.body.mode === "full" && full.body.ownerId === owner,
        "owned full wire head",
      );
      const version = full.body.state.people.find((p) =>
        p.id === "wire-person"
      ).photo;
      assert(
        version ===
          "hisaab-photo-v1:" + createHash("sha256").update(photo).digest("hex"),
        "content version",
      );
      const image = await request({ action: "photos", versions: [version] });
      assert(
        image.body.assets[version] === photo,
        "private exact-version readback",
      );
      assert(
        (await request({ action: "photos", versions: [version] }, null))
          .status === 401,
        "anonymous image denied",
      );
      assert(
        (await request({ action: "photos", versions: Array(9).fill(version) }))
          .status === 400,
        "bounded asset batch",
      );
      await submit("wire-income", "income", {
        accountId: "bank",
        amountMinor: "1",
        date: "2026-12-02",
      });
      const delta = await request({
        action: "pull",
        wireVersion: 2,
        after: full.body.cursor,
        epoch: full.body.epoch,
        tag: full.body.tag,
      });
      assert(
        delta.body.mode === "delta" && delta.body.patches.length === 1,
        "incremental history",
      );
      assert(
        !JSON.stringify(delta.body).includes(photo),
        "unchanged images not retransmitted",
      );
      const unchanged = await request({
        action: "pull",
        wireVersion: 2,
        after: delta.body.cursor,
        epoch: delta.body.epoch,
        tag: delta.body.tag,
      });
      assert(unchanged.body.unchanged === true, "unchanged head is small");
      assert(
        (await request({ action: "pull" })).body.state.people.find((p) =>
          p.id === "wire-person"
        ).photo === photo,
        "legacy and backup authority stays complete",
      );
      journalDown = true;
      assert(
        (await request({ action: "photos", versions: [version] })).status ===
          503,
        "journal outage closes image access",
      );
      journalDown = false;
    },
  );
  await check(
    "Deno migration is bounded, authenticated and atomic across retries",
    async () => {
      const id = migrationOwner, sid = migrationSession;
      await admin.query("INSERT INTO auth.users VALUES($1)", [id]);
      await admin.query("INSERT INTO auth.sessions VALUES($1,$2,null)", [
        sid,
        id,
      ]);
      const bearer = token.split(".")[0] + "." +
        Buffer.from(
          JSON.stringify({
            sub: id,
            session_id: sid,
            role: "authenticated",
            aud: "authenticated",
            exp: Math.floor(Date.now() / 1000) + 3600,
          }),
        ).toString("base64url") + ".synthetic";
      tokens.set(bearer, { owner: id, session: sid });
      const body = {
        action: "migrate",
        batch: "device-migration-" + "d".repeat(64),
        epoch: 1,
        commands: [{
          op: "legacy-account",
          kind: "create_account",
          payload: {
            id: "legacy-bank",
            name: "Bank",
            kind: "bank",
            amountMinor: "9007199254740993",
            date: "2026-12-01",
            _currency: "PKR",
            _expected: {},
          },
        }],
      };
      assert(
        (await request(body, null)).status === 401,
        "anonymous migration denied",
      );
      assert(
        (await request({ ...body, padding: "x".repeat(2100000) }, bearer))
          .status === 413,
        "migration body bounded",
      );
      assert(
        (await request({ action: "pull", padding: "x".repeat(300000) }, bearer))
          .status === 413,
        "ordinary request bound retained",
      );
      assert(
        (await request(
          { ...body, preview: true, padding: "x".repeat(300000) },
          bearer,
        )).body.status === "ready",
        "bounded migration preview supported",
      );
      assert(
        (await admin.query(
          "SELECT count(*)::int AS n FROM hisaab.sync_receipts WHERE owner_id=$1",
          [id],
        )).rows[0].n === 0,
        "preview created no financial receipt",
      );
      const accepted = await request({
        ...body,
        state: { accounts: [{ balance: "1" }] },
      }, bearer);
      assert(
        accepted.status === 200 &&
          accepted.body.state.accounts[0].balance === "9007199254740993",
        "shared engine decides exact projection",
      );
      assert(
        (await request(body, bearer)).body.cursor === "1",
        "lost acknowledgement deduplicates",
      );
      journalDown = true;
      assert(
        (await request(body, bearer)).status === 503,
        "independent status outage blocks retry",
      );
      journalDown = false;
      await admin.query("DELETE FROM auth.sessions WHERE id=$1", [sid]);
      assert(
        (await request(body, bearer)).body.status !== "accepted",
        "revoked live session denied",
      );
    },
  );
  await check(
    "anonymous requests and revoked live sessions lose access",
    async () => {
      assert(
        (await request({ action: "pull" }, null)).status === 401,
        "anonymous denied",
      );
      const savedSpace = (await admin.query(
        "SELECT * FROM hisaab.sync_spaces WHERE owner_id=$1",
        [owner],
      )).rows[0];
      journalDown = true;
      assert(
        (await request({ action: "pull" })).status === 503,
        "journal unavailable denies read",
      );
      const before = (await admin.query(
        "SELECT cursor FROM hisaab.sync_spaces WHERE owner_id=$1",
        [owner],
      )).rows[0].cursor;
      assert(
        (await submit("outage-write", "income", {
          accountId: "bank",
          amountMinor: "100",
          date: "2026-12-02",
        })).status === 503,
        "journal unavailable denies write",
      );
      assert(
        (await admin.query(
          "SELECT cursor FROM hisaab.sync_spaces WHERE owner_id=$1",
          [owner],
        )).rows[0].cursor === before,
        "outage posts no money",
      );
      journalDown = false;
      journalWriteFail = true;
      assert(
        (await request({ action: "delete" })).status === 503,
        "failed journal write does not acknowledge deletion",
      );
      assert(
        (await request({ action: "pull" })).status === 200,
        "failed uncommitted deletion remains accessible",
      );
      journalWriteFail = false;
      finalizeFailOnce = true;
      assert(
        (await request({ action: "delete" })).status === 503,
        "interrupted finalization requires retry",
      );
      assert(
        (await request({ action: "pull" })).body.status === "deleted",
        "durable journal revokes before database retry",
      );
      const status = await request({ action: "pull" });
      assert(
        status.body.ownerId === owner &&
          Date.parse(status.body.purgeDue) > Date.now(),
        "deletion confirmation belongs to authenticated owner",
      );
      const deleted = await request({ action: "delete" });
      assert(deleted.body.status === "deleting", "delete");
      assert(
        (await request({ action: "delete" })).body.purgeDue ===
          deleted.body.purgeDue,
        "lost deletion response has stable deadline",
      );
      assert(
        (await request({ action: "pull" })).body.status === "deleted",
        "revoked access",
      );
      assert(
        (await admin.query(
          "SELECT count(*)::int n FROM hisaab.sync_spaces WHERE owner_id=$1",
          [owner],
        ))
          .rows[0].n === 0,
        "active financial copy cleared",
      );
      assert(
        (await admin.query(
          "SELECT count(*)::int AS n FROM hisaab.sync_spaces WHERE owner_id<>$1 AND state->'accounts'->0->>'balance'='9007199254740993'",
          [owner],
        )).rows[0].n === 1,
        "deletion preserves the other migrated account",
      );
      // Simulate a database snapshot rollback including a fresh session. The
      // independent journal still prevents access and new financial commands.
      await admin.query(
        "DELETE FROM hisaab.deletion_register WHERE owner_id=$1",
        [owner],
      );
      await admin.query("INSERT INTO auth.sessions VALUES($1,$2,null)", [
        session,
        owner,
      ]);
      await admin.query(
        "INSERT INTO hisaab.sync_spaces(owner_id,state,cursor,restore_epoch,updated_at) VALUES($1,$2,$3,$4,$5)",
        [
          owner,
          savedSpace.state,
          savedSpace.cursor,
          savedSpace.restore_epoch,
          savedSpace.updated_at,
        ],
      );
      assert(
        (await request({ action: "pull" })).body.status === "deleted",
        "rollback cannot resurrect deleted owner",
      );
      assert(
        (await submit("resurrected-write", "income", {
          accountId: "bank",
          amountMinor: "100",
          date: "2026-12-02",
        })).body.status === "deleted",
        "rollback cannot accept old owner writes",
      );
      await request({ action: "delete" });
    },
  );
  await fs.writeFile(
    path.join(repo, "docs/feasibility/edge-http-results.json"),
    JSON.stringify(
      {
        checkedAt: new Date().toISOString(),
        results,
        limitations: [
          "Real Deno handler, shared JavaScript engine and PostgreSQL; synthetic localhost Auth/PostgREST adapters, not hosted Supabase JWT/provider proof.",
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
  worker?.kill();
  if (adapter) await new Promise((resolve) => adapter.close(resolve));
  await pool?.end();
  await admin?.end();
  if (started) await cluster.stop();
  await fs.writeFile(path.join(runtime, "test.log"), messages.join("\n")).catch(
    () => {},
  );
}
