import test from "node:test";
import assert from "node:assert/strict";
import { randomBytes } from "node:crypto";
import { spawnSync } from "node:child_process";
import { fileURLToPath } from "node:url";
import {
  archiveCheckpointVersions,
  canonicalCheckpointVersions,
  checkpointProject,
  checkpointVersions,
  deviceCheckpointVersions,
  digest,
  openCheckpoint,
  runTool,
  sealCheckpoint,
  toolEnvironment,
  wireCheckpointVersions,
} from "../database_checkpoint.mjs";
const fixture = () => ({
  format: "hisaab-database-checkpoint-v1",
  projectId: checkpointProject,
  capturedAt: new Date().toISOString(),
  inventory: { migrations: checkpointVersions.map((version) => ({ version })) },
  dump: Buffer.from("PGDMP synthetic private identity").toString("base64"),
  dumpSha256: digest(Buffer.from("PGDMP synthetic private identity")),
});

test("operator checkpoint authenticates exact project, full dump and independent encryption key", () => {
  const key = randomBytes(32).toString("hex"),
    payload = fixture(),
    sealed = sealCheckpoint(payload, key);
  assert.ok(!sealed.toString().includes("private identity"));
  assert.deepEqual(openCheckpoint(sealed, key), payload);
  assert.throws(() => openCheckpoint(sealed, randomBytes(32).toString("hex")));
  const corrupt = JSON.parse(sealed);
  corrupt.projectId = "other";
  assert.throws(() =>
    openCheckpoint(Buffer.from(JSON.stringify(corrupt)), key)
  );
  corrupt.projectId = checkpointProject;
  corrupt.tag = "00".repeat(16);
  assert.throws(() =>
    openCheckpoint(Buffer.from(JSON.stringify(corrupt)), key)
  );
  const wrong = fixture();
  wrong.dumpSha256 = "00".repeat(32);
  assert.throws(() => openCheckpoint(sealCheckpoint(wrong, key), key));
  const canonical = fixture();
  canonical.inventory.migrations = canonicalCheckpointVersions.map(
    (version) => ({ version }),
  );
  assert.deepEqual(
    openCheckpoint(sealCheckpoint(canonical, key), key),
    canonical,
  );
  canonical.inventory.migrations = archiveCheckpointVersions.map((version) => ({
    version,
  }));
  assert.deepEqual(
    openCheckpoint(sealCheckpoint(canonical, key), key),
    canonical,
  );
  canonical.inventory.migrations = deviceCheckpointVersions.map((version) => ({
    version,
  }));
  assert.throws(() => openCheckpoint(sealCheckpoint(canonical, key), key));
  canonical.inventory.triggersSha256 = "a".repeat(64);
  assert.deepEqual(
    openCheckpoint(sealCheckpoint(canonical, key), key),
    canonical,
  );
  canonical.inventory.migrations.push({ version: "20261203999999" });
  assert.throws(() => openCheckpoint(sealCheckpoint(canonical, key), key));
  canonical.inventory.migrations = wireCheckpointVersions.map((version) => ({
    version,
  }));
  assert.deepEqual(
    openCheckpoint(sealCheckpoint(canonical, key), key),
    canonical,
  );
  delete canonical.inventory.triggersSha256;
  assert.throws(() => openCheckpoint(sealCheckpoint(canonical, key), key));
  wrong.dumpSha256 = payload.dumpSha256;
  wrong.inventory.migrations.pop();
  assert.throws(() => openCheckpoint(sealCheckpoint(wrong, key), key));
});

test("native tools receive fixed TLS options and reject non-loopback plaintext", () => {
  const connection = {
    host: "example.supabase.com",
    port: 5432,
    user: "operator",
    password: "private",
  };
  const env = toolEnvironment(connection, "public-root.crt");
  assert.equal(env.PGSSLMODE, "verify-full");
  assert.equal(env.PGSSLROOTCERT, "public-root.crt");
  assert.ok(!("NODE_OPTIONS" in env));
  assert.ok(!("PGSERVICE" in env));
  assert.throws(() => toolEnvironment(connection));
  assert.equal(
    toolEnvironment({ ...connection, host: "127.0.0.1" }).PGSSLMODE,
    "disable",
  );
});

test("PostgreSQL tool failures and bounded outputs never reflect private diagnostics", async () => {
  const marker = "synthetic-private-do-not-print";
  await assert.rejects(
    runTool(process.execPath, [
      "-e",
      `process.stderr.write('${marker}');process.exit(1)`,
    ], { env: {} }),
    (error) =>
      !String(error).includes(marker) && error.category === "tool-failed",
  );
  await assert.rejects(
    runTool(
      process.execPath,
      ["-e", "process.stdout.write('x'.repeat(2048))"],
      { env: {}, maximum: 128 },
    ),
  );
  await assert.rejects(
    runTool(process.execPath, ["-e", "setInterval(()=>{},1000)"], {
      env: {},
      timeout: 50,
    }),
  );
});

test("checkpoint CLI rejects foreign and oversized protected input without reflecting it", () => {
  const target = fileURLToPath(
    new URL("../checkpoint-database.mjs", import.meta.url),
  );
  const marker = "synthetic-private-do-not-print";
  for (
    const input of [
      JSON.stringify({ projectId: "other", password: marker }),
      marker.repeat(1000),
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
    assert.deepEqual(JSON.parse(result.stdout), {
      status: "database-checkpoint-failed",
      phase: "input",
    });
  }
});
