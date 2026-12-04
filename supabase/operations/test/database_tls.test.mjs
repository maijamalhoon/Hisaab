import test from "node:test";
import assert from "node:assert/strict";
import { rootCertificates } from "node:tls";
import pg from "pg";
import {
  archiveDatabaseConnectionString,
  databaseConnectionOptions,
  databaseFailure,
  databaseTls,
} from "../database_tls.mjs";

test("owner-managed password stays bound to the restricted pooler and survives URL metacharacters without changing TLS", () => {
  const password = "synthetic:@/?#%+! password";
  const result = archiveDatabaseConnectionString({
    HISAAB_ARCHIVE_DATABASE_PASSWORD: password,
  });
  const parsed = new URL(result);
  assert.equal(decodeURIComponent(parsed.password), password);
  assert.equal(
    new pg.Client(databaseConnectionOptions(result)).connectionParameters
      .password,
    password,
  );
  assert.equal(parsed.hostname, "aws-0-ap-northeast-2.pooler.supabase.com");
  assert.equal(parsed.username, "hisaab_archive_worker.dbabgqndqrfsjusljmmo");
  assert.equal(parsed.port, "5432");
  assert.equal(parsed.pathname, "/postgres");
  assert.equal(databaseConnectionOptions(result).ssl.rejectUnauthorized, true);
  assert.equal(
    archiveDatabaseConnectionString({ HISAAB_OPERATIONS_DB_URL: "existing" }),
    "existing",
  );
  for (
    const invalid of [
      "",
      "short",
      "x".repeat(4097),
      "synthetic-private\npassword",
      "synthetic-private\ud800password",
    ]
  ) {
    assert.throws(
      () =>
        archiveDatabaseConnectionString({
          HISAAB_ARCHIVE_DATABASE_PASSWORD: invalid,
        }),
      (error) =>
        error.message === "Archive database configuration is not ready.",
    );
  }
  assert.throws(() =>
    archiveDatabaseConnectionString({
      HISAAB_ARCHIVE_DATABASE_PASSWORD: password,
      HISAAB_OPERATIONS_DB_URL: result,
    })
  );
});
test("database URL parameters cannot replace pinned TLS or redirect password authentication", () => {
  const base = "postgres://synthetic:synthetic-password@db.example/postgres";
  const config = databaseConnectionOptions(base + "?sslmode=verify-full");
  assert.equal(config.connectionString, base);
  assert.equal(config.ssl.rejectUnauthorized, true);
  assert.match(config.ssl.ca, /BEGIN CERTIFICATE/);
  for (
    const query of [
      "sslmode=disable",
      "sslmode=no-verify",
      "sslrootcert=other",
      "sslcert=other",
      "host=evil.test",
      "password=replaced",
      "sslmode=verify-full&host=evil.test",
    ]
  ) {
    assert.throws(() => databaseConnectionOptions(base + "?" + query));
  }
});
test("database TLS pins the official CA and retains chain/hostname verification", () => {
  const ssl = databaseTls();
  assert.equal(ssl.rejectUnauthorized, true);
  assert.match(ssl.ca, /BEGIN CERTIFICATE/);
  assert.equal(ssl.checkServerIdentity, undefined); // Node's normal hostname check.
  assert.throws(() => databaseTls({ certificate: rootCertificates[0] }));
  assert.throws(() => databaseTls({ certificate: "corrupt" }));
  assert.throws(() => databaseTls({ now: Date.parse("2032-01-01") }));
  assert.throws(() => databaseTls({ now: Date.parse("2020-01-01") }));
});
test("database diagnostics distinguish TLS/auth/network without reflecting provider secrets", () => {
  for (
    const [code, expected] of [
      ["28P01", "authentication-rejected"],
      ["SELF_SIGNED_CERT_IN_CHAIN", "tls-certificate"],
      ["ECONNREFUSED", "network"],
      ["42501", "inventory-permission"],
      ["malicious-private-password", "verification-failed"],
    ]
  ) {
    const result = databaseFailure({
      code,
      message: "synthetic-private-password",
      detail: "sensitive",
    }, "TLS connection");
    assert.equal(result.code, expected);
    assert.ok(!JSON.stringify(result).includes("private-password"));
  }
});
