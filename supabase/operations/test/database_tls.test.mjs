import test from "node:test";
import assert from "node:assert/strict";
import { rootCertificates } from "node:tls";
import { databaseTls, databaseFailure, databaseConnectionOptions } from "../database_tls.mjs";
test("database URL parameters cannot replace pinned TLS or redirect password authentication", () => {
  const base = "postgres://synthetic:synthetic-password@db.example/postgres";
  const config = databaseConnectionOptions(base + "?sslmode=verify-full");
  assert.equal(config.connectionString, base);
  assert.equal(config.ssl.rejectUnauthorized, true);
  assert.match(config.ssl.ca, /BEGIN CERTIFICATE/);
  for (const query of ["sslmode=disable", "sslmode=no-verify", "sslrootcert=other",
    "sslcert=other", "host=evil.test", "password=replaced", "sslmode=verify-full&host=evil.test"]) {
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
  for (const [code, expected] of [["28P01","authentication-rejected"],
    ["SELF_SIGNED_CERT_IN_CHAIN","tls-certificate"], ["ECONNREFUSED","network"],
    ["42501","inventory-permission"], ["malicious-private-password","verification-failed"]]) {
    const result = databaseFailure({ code, message:"synthetic-private-password", detail:"sensitive" }, "TLS connection");
    assert.equal(result.code, expected);
    assert.ok(!JSON.stringify(result).includes("private-password"));
  }
});
