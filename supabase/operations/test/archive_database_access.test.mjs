import test from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { fileURLToPath } from "node:url";
import { createHash } from "node:crypto";
import {
  archivePasswordVerifier,
  verifyPersistedArchiveCandidate,
} from "../archive_worker_access.mjs";

test("provisioning requires the same durable candidate password, project and expiry before a hosted change", () => {
  const password = "a".repeat(64), expiresAt = "2027-01-01T00:00:00.000Z";
  const candidate = {
    format: "hisaab-archive-database-dpapi-v1",
    projectId: "dbabgqndqrfsjusljmmo",
    expiresAt,
    passwordSha256: createHash("sha256").update(password).digest("hex"),
    passwordDpapi: "synthetic-dpapi-envelope-".repeat(10),
  };
  verifyPersistedArchiveCandidate(candidate, password, expiresAt);
  for (
    const changed of [
      { passwordSha256: "b".repeat(64) },
      { expiresAt: "2028-01-01T00:00:00.000Z" },
      { projectId: "foreign" },
      { passwordDpapi: "" },
    ]
  ) {
    assert.throws(() =>
      verifyPersistedArchiveCandidate(
        { ...candidate, ...changed },
        password,
        expiresAt,
      )
    );
  }
});

test("archive credential derivation rejects unsafe values and produces salted SCRAM without a plaintext SQL password", () => {
  const password = "a".repeat(64);
  const first = archivePasswordVerifier(password),
    second = archivePasswordVerifier(password);
  assert.match(
    first,
    /^SCRAM-SHA-256\$16384:[A-Za-z0-9+/]+=*\$[A-Za-z0-9+/]+=*:[A-Za-z0-9+/]+=*$/,
  );
  assert.notEqual(first, second);
  assert.ok(!first.includes(password));
  assert.throws(() => archivePasswordVerifier("bad' injected"));
});

test("archive database setup rejects foreign and oversized private stdin without reflecting it", () => {
  const secret = "synthetic-private-never-print";
  const target = fileURLToPath(
    new URL("../prepare-archive-database.mjs", import.meta.url),
  );
  for (
    const input of [
      JSON.stringify({ projectId: "foreign", operatorPassword: secret }),
      secret.repeat(1000),
    ]
  ) {
    const result = spawnSync(process.execPath, [target], {
      input,
      encoding: "utf8",
      timeout: 10000,
    });
    assert.ifError(result.error);
    assert.equal(result.status, 1);
    assert.equal(result.stderr, "");
    assert.ok(!result.stdout.includes(secret));
    assert.deepEqual(JSON.parse(result.stdout), {
      status: "archive-database-setup-stopped",
      phase: "input",
      existingCredentialPreserved: true,
      automaticRotationAttempted: false,
    });
  }
});
