// Exercises the real Deno handler and shared engine against real PostgreSQL.
// Auth/PostgREST HTTP adapters use synthetic identities; this does not verify
// hosted JWT signatures, real email delivery or provider configuration.
import EmbeddedPostgres from "embedded-postgres";
import pg from "pg";
import fs from "node:fs/promises";
import path from "node:path";
import http from "node:http";
import net from "node:net";
import { spawn } from "node:child_process";
import { randomUUID } from "node:crypto";
import { fileURLToPath } from "node:url";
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
      if (req.url === "/rest/v1/rpc/hisaab_sync_read") {
        result = await client.query("SELECT public.hisaab_sync_read($1,$2) r", [
          body.p_after ?? null,
          body.p_epoch ?? null,
        ]);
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
      } else if (req.url === "/rest/v1/rpc/hisaab_delete_account") {
        result = await client.query("SELECT public.hisaab_delete_account() r");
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
      SUPABASE_URL: `http://127.0.0.1:${port}`,
      SUPABASE_SERVICE_ROLE_KEY: "synthetic-service",
      SUPABASE_ANON_KEY: "synthetic-anon",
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
      const before = await request({ action: "pull" });
      assert(
        before.status === 200 && before.body.state.currency === "PKR",
        "bootstrap",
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
    "anonymous requests and revoked live sessions lose access",
    async () => {
      assert(
        (await request({ action: "pull" }, null)).status === 401,
        "anonymous denied",
      );
      const deleted = await request({ action: "delete" });
      assert(deleted.body.status === "deleting", "delete");
      assert(
        (await request({ action: "pull" })).status === 401,
        "revoked access",
      );
      assert(
        (await admin.query("SELECT count(*)::int n FROM hisaab.sync_spaces"))
          .rows[0].n === 0,
        "active financial copy cleared",
      );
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
