import test from "node:test";
import assert from "node:assert/strict";
import { DatabaseSync } from "node:sqlite";
import { readFileSync } from "node:fs";
import { createHash } from "node:crypto";
import { handleControlRequest } from "../../../recovery/control/worker.mjs";

const schema = readFileSync(
  new URL("../../../recovery/control/schema.sql", import.meta.url),
  "utf8",
);
const prefix = "hisaab/synthetic-pilot/";
const registryId = "00000000-0000-4000-8000-000000000001";
const tokens = Object.fromEntries(
  ["edge", "archive", "monitor", "operator"].map((
    role,
    i,
  ) => [role, String(i + 1).repeat(64)]),
);
const value = (s = "opaque encrypted synthetic record") =>
  Buffer.from(s).toString("base64");
const head = prefix + "latest.hisaab-service";
const journal = prefix + "revocation-journal.hisaab-service";
const generation = prefix + "restore-generation.hisaab-service";
const revoke = (n = 1) =>
  prefix + `revocations/${n.toString(16).padStart(64, "0")}.hisaab-service`;
const reference = prefix + `archive-refs/${"a".repeat(64)}.hisaab-service`;

// Real SQLite exercises SQL/constraints/transactions. This binding models D1's
// prepare/bind/first/batch interface, not the Cloudflare network/CPU/quota runtime.
class SqliteD1 {
  db = new DatabaseSync(":memory:");
  queries = [];
  unavailable = false;
  beforeFirst;
  constructor() {
    this.db.exec(schema);
  }
  withSession() {
    assert.fail("Revocations must read primary without Sessions API");
  }
  prepare(sql) {
    this.queries.push(sql);
    const self = this;
    return {
      bind(...args) {
        return {
          rows() {
            if (self.unavailable) {
              throw Error(
                "Quota exceeded with private provider details",
              );
            }
            return self.db.prepare(sql).all(...args);
          },
          async first() {
            self.beforeFirst?.(sql);
            return this.rows()[0] ?? null;
          },
        };
      },
    };
  }
  async batch(statements) {
    this.db.exec("BEGIN");
    try {
      const results = statements.map((stmt) => ({
        success: true,
        results: stmt.rows(),
      }));
      this.db.exec("COMMIT");
      return results;
    } catch (error) {
      this.db.exec("ROLLBACK");
      throw error;
    }
  }
  initialize(recoveryId = "synthetic-pilot", id = registryId) {
    this.db.prepare("INSERT INTO control_registry VALUES (1,1,?,?)").run(
      recoveryId,
      id,
    );
  }
}

function fixture(t, initialize = true) {
  const db = new SqliteD1();
  if (initialize) db.initialize();
  t.after(() => db.db.close());
  const env = {
    CONTROL_DB: db,
    HISAAB_RECOVERY_ID: "synthetic-pilot",
    HISAAB_REGISTRY_ID: registryId,
    HISAAB_ROLE_HASHES: JSON.stringify(
      Object.fromEntries(
        Object.entries(tokens).map((
          [role, token],
        ) => [role, createHash("sha256").update(token).digest("hex")]),
      ),
    ),
  };
  const request = (op, input, role = "archive", options = {}) =>
    handleControlRequest(
      new Request(`https://control.example/v1/${op}`, {
        method: "POST",
        headers: {
          authorization: `Hisaab ${role}:${tokens[role]}`,
          "content-type": "application/json",
          ...options.headers,
        },
        body: JSON.stringify(input),
      }),
      env,
    );
  return { db, env, request };
}

test("control missing/wrong registry fails closed; only a live matching registry permits an absent result", async (t) => {
  const f = fixture(t, false);
  assert.equal(
    (await f.request("read", { key: revoke() }, "edge")).status,
    503,
  );
  assert.equal(
    (await f.request("create", { key: revoke(), value: value() }, "edge"))
      .status,
    503,
  );
  assert.equal(
    f.db.db.prepare("SELECT count(*) n FROM control_records").get().n,
    0,
  );
  f.db.initialize();
  const missing = await f.request("read", { key: revoke() }, "edge");
  assert.equal(missing.status, 404);
  assert.deepEqual(await missing.json(), { absent: true });
  f.env.HISAAB_REGISTRY_ID = "00000000-0000-4000-8000-000000000002";
  assert.equal(
    (await f.request("read", { key: revoke() }, "edge")).status,
    503,
  );
  assert.equal(
    (await f.request("list", { prefix: prefix + "revocations/" })).status,
    503,
  );
});

test("control authenticates distinct scoped roles and refuses incomplete or ambiguous settings", async (t) => {
  const f = fixture(t);
  for (
    const authorization of [
      "",
      "Bearer token",
      `Hisaab edge:${tokens.archive}`,
      `Hisaab unknown:${tokens.edge}`,
    ]
  ) {
    const response = await f.request("read", { key: revoke() }, "edge", {
      headers: { authorization },
    });
    assert.equal(response.status, 401);
  }
  const queries = f.db.queries.length;
  f.env.HISAAB_ROLE_HASHES = JSON.stringify({ edge: "ab".repeat(32) });
  assert.equal(
    (await f.request("read", { key: revoke() }, "edge")).status,
    503,
  );
  assert.equal(f.db.queries.length, queries);
});

test("control revocations and journal identity are immutable with original bytes/etag retained", async (t) => {
  const f = fixture(t);
  assert.equal(
    (await f.request("create", { key: journal, value: value() }, "edge"))
      .status,
    403,
  );
  assert.equal(
    (await f.request("create", { key: journal, value: value() }, "operator"))
      .status,
    200,
  );
  const first = await (await f.request("create", {
    key: revoke(),
    value: value("first deadline"),
  }, "edge")).json();
  assert.equal(
    (await f.request("create", {
      key: revoke(),
      value: value("later deadline"),
    }, "edge")).status,
    412,
  );
  for (const role of ["edge", "archive", "monitor", "operator"]) {
    assert.equal(
      (await f.request("cas", {
        key: revoke(),
        value: value("replacement"),
        etag: first.etag,
      }, role)).status,
      403,
    );
    assert.equal(
      (await f.request("remove", { key: revoke(), etag: first.etag }, role))
        .status,
      403,
    );
  }
  const restored = await (await f.request("read", { key: revoke() }, "edge"))
    .json();
  assert.deepEqual(restored, first);
  assert.throws(
    () =>
      f.db.db.prepare("UPDATE control_records SET value = ? WHERE key = ?").run(
        value(),
        revoke(),
      ),
    /Immutable/,
  );
  assert.throws(
    () =>
      f.db.db.prepare("DELETE FROM control_records WHERE key = ?").run(
        revoke(),
      ),
    /Retained/,
  );
  assert.throws(
    () => f.db.db.exec("DELETE FROM control_registry"),
    /Stable registry/,
  );
});

test("control concurrent CAS has one winner and stale/ABA attempts cannot replace it", async (t) => {
  const f = fixture(t);
  const original =
    await (await f.request("create", { key: head, value: value("original") }))
      .json();
  const results = await Promise.all(
    ["run one", "run two"].map((s) =>
      f.request("cas", { key: head, value: value(s), etag: original.etag })
    ),
  );
  assert.deepEqual(results.map((r) => r.status).sort(), [200, 412]);
  const winner = await (await f.request("read", { key: head }, "monitor"))
    .json();
  assert.notEqual(winner.etag, original.etag);
  assert.equal(
    (await f.request("cas", {
      key: head,
      value: original.value,
      etag: original.etag,
    })).status,
    412,
  );
  assert.deepEqual(
    await (await f.request("read", { key: head })).json(),
    winner,
  );
  assert.equal(
    (await f.request(
      "cas",
      { key: head, value: value(), etag: winner.etag },
      "edge",
    )).status,
    403,
  );
});

test("control restore generations require operator CAS and cannot be deleted", async (t) => {
  const f = fixture(t);
  assert.equal(
    (await f.request("create", { key: generation, value: value() })).status,
    403,
  );
  const original = await (await f.request(
    "create",
    { key: generation, value: value() },
    "operator",
  )).json();
  const changed = await f.request("cas", {
    key: generation,
    value: value("next epoch"),
    etag: original.etag,
  }, "operator");
  assert.equal(changed.status, 200);
  assert.equal(
    (await f.request(
      "remove",
      { key: generation, etag: original.etag },
      "operator",
    )).status,
    403,
  );
});

test("control references require conditional deletion; monitors and Edge cannot mutate archive control", async (t) => {
  const f = fixture(t);
  const ref =
    await (await f.request("create", { key: reference, value: value() }))
      .json();
  for (const role of ["edge", "monitor", "operator"]) {
    assert.equal(
      (await f.request("remove", { key: reference, etag: ref.etag }, role))
        .status,
      403,
    );
  }
  assert.equal(
    (await f.request("read", { key: reference }, "edge")).status,
    403,
  );
  assert.equal(
    (await f.request("remove", { key: reference, etag: registryId })).status,
    412,
  );
  assert.equal(
    (await f.request("remove", { key: reference, etag: ref.etag })).status,
    200,
  );
  assert.equal((await f.request("read", { key: reference })).status, 404);
  assert.equal(
    (await f.request("remove", { key: head, etag: ref.etag })).status,
    403,
  );
});

test("control listing reads primary, has indexed bounded pagination and does not expose ciphertext", async (t) => {
  const f = fixture(t);
  for (let i = 1; i <= 102; i++) {
    assert.equal(
      (await f.request("create", {
        key: revoke(i),
        value: value(`private ${i}`),
      }, "edge")).status,
      200,
    );
  }
  const one =
    await (await f.request("list", { prefix: prefix + "revocations/" })).json();
  assert.equal(one.keys.length, 100);
  assert.equal(one.after, revoke(100));
  const two = await (await f.request("list", {
    prefix: prefix + "revocations/",
    after: one.after,
  })).json();
  assert.deepEqual(two, { keys: [revoke(101), revoke(102)], after: null });
  assert.equal(JSON.stringify(one).includes(value("private 1")), false);
  assert.equal(
    (await f.request("list", { prefix: prefix + "revocations/" }, "edge"))
      .status,
    403,
  );
  const plan = f.db.db.prepare(
    "EXPLAIN QUERY PLAN SELECT key FROM control_records WHERE key >= ? AND key < ? AND key > ? ORDER BY key LIMIT 101",
  )
    .all(prefix + "revocations/", prefix + "revocations/~", "");
  assert.ok(
    plan.some((row) =>
      row.detail.includes("SEARCH") && row.detail.includes("PRIMARY KEY")
    ),
  );
});

test("control rejects foreign/malformed paths, plaintext, noncanonical base64 and oversized bodies", async (t) => {
  const f = fixture(t);
  for (
    const key of [
      head.replace("synthetic-pilot", "other-pilot"),
      prefix + "owners/file",
      prefix + "revocations/../latest.hisaab-service",
      "' OR 1=1--",
    ]
  ) {
    assert.equal((await f.request("read", { key })).status, 400);
  }
  for (
    const bytes of [
      "raw plaintext",
      "",
      "Zg=",
      "Zh==",
      Buffer.alloc(16385).toString("base64"),
    ]
  ) {
    assert.equal(
      (await f.request("create", { key: head, value: bytes })).status,
      400,
    );
  }
  assert.equal(
    (await f.request("read", { key: head, unexpected: true })).status,
    400,
  );
  assert.equal(
    (await f.request("read", { key: head }, "archive", {
      headers: { "content-length": "999999" },
    })).status,
    413,
  );
  assert.equal(
    f.db.db.prepare("SELECT count(*) n FROM control_records").get().n,
    0,
  );
});

test("control registry changes between precheck and write cannot authorize a mutation", async (t) => {
  const f = fixture(t);
  f.db.beforeFirst = (sql) => {
    if (!sql.startsWith("INSERT INTO control_records")) return;
    f.db.beforeFirst = undefined;
    // Simulate a privileged configuration replacement, beyond the API/trigger.
    f.db.db.exec("DROP TRIGGER stable_registry_update");
    f.db.db.prepare("UPDATE control_registry SET registry_id = ?").run(
      "00000000-0000-4000-8000-000000000002",
    );
  };
  assert.equal(
    (await f.request("create", { key: head, value: value() })).status,
    503,
  );
  assert.equal(
    f.db.db.prepare("SELECT count(*) n FROM control_records").get().n,
    0,
  );
});

test("control corrupt stored envelopes and actual oversized streams fail without private errors", async (t) => {
  const f = fixture(t);
  f.db.db.prepare("INSERT INTO control_records VALUES (?,?,?,?)").run(
    head,
    "head",
    registryId,
    "!!!!",
  );
  assert.equal((await f.request("read", { key: head })).status, 503);
  assert.equal(
    (await f.request("read", { key: head, large: "x".repeat(40000) })).status,
    413,
  );
});

test("control outage/quota failure cannot become absence; reads never cache revocation absence", async (t) => {
  const f = fixture(t);
  assert.equal(
    (await f.request("read", { key: revoke() }, "edge")).status,
    404,
  );
  assert.equal(
    (await f.request("create", { key: revoke(), value: value() }, "edge"))
      .status,
    200,
  );
  assert.equal(
    (await f.request("read", { key: revoke() }, "edge")).status,
    200,
  );
  f.db.unavailable = true;
  for (
    const [operation, input] of [["read", { key: revoke() }], ["list", {
      prefix: prefix + "revocations/",
    }], ["create", { key: head, value: value() }]]
  ) {
    const response = await f.request(operation, input);
    assert.equal(response.status, 503);
    assert.equal(response.headers.get("cache-control"), "no-store");
    assert.deepEqual(await response.json(), {
      error: "Control request failed",
    });
  }
});
