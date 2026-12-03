import test from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { fileURLToPath } from "node:url";

const entry = fileURLToPath(new URL("../inspect-b2.mjs", import.meta.url));
const secret = "synthetic-scoped-credential-never-print";

test("B2 inspection CLI redacts malformed and oversized private input without a provider request", () => {
  for (const input of ["not-json-" + secret, "x".repeat(65537) + secret]) {
    const result = spawnSync(process.execPath, [entry], {
      input,
      encoding: "utf8",
      timeout: 10000,
    });
    assert.ifError(result.error);
    assert.equal(result.status, 1);
    assert.ok(
      !result.stdout.includes(secret) && !result.stderr.includes(secret),
    );
    const diagnostic = JSON.parse(result.stdout);
    assert.equal(diagnostic.status, "failed-b2-inspect");
    assert.ok(["read-input", "parse-input"].includes(diagnostic.phase));
    assert.deepEqual(diagnostic.adapterLines, []);
  }
});

test("B2 inspection CLI reports only fixed diagnostics for rejected credential configuration", () => {
  const result = spawnSync(process.execPath, [entry], {
    input: JSON.stringify({
      accountId: "account",
      bucketId: "bucket",
      keyId: "scoped-key",
      applicationKey: secret,
      recoveryId: "synthetic-pilot",
      role: "invalid-role",
    }),
    encoding: "utf8",
    timeout: 10000,
  });
  assert.ifError(result.error);
  assert.equal(result.status, 1);
  assert.ok(!result.stdout.includes(secret) && !result.stderr.includes(secret));
  const diagnostic = JSON.parse(result.stdout);
  assert.equal(diagnostic.phase, "construct-client");
  assert.equal(diagnostic.code, "validation");
  assert.deepEqual(diagnostic.checks, {});
  assert.ok(diagnostic.adapterLines.every(Number.isInteger));
});
