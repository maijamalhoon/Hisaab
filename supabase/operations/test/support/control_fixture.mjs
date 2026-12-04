import assert from "node:assert/strict";
import { DatabaseSync } from "node:sqlite";
import { readFileSync } from "node:fs";
import { createHash } from "node:crypto";
import { handleControlRequest } from "../../../../recovery/control/worker.mjs";

const schema = readFileSync(
  new URL("../../../../recovery/control/schema.sql", import.meta.url),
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
          "x-hisaab-recovery-id": "synthetic-pilot",
          "x-hisaab-registry-id": registryId,
          ...options.headers,
        },
        body: JSON.stringify(input),
      }),
      env,
    );
  return { db, env, request };
}

export {
  fixture,
  generation,
  head,
  journal,
  prefix,
  reference,
  registryId,
  revoke,
  tokens,
  value,
};
