import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs/promises";
import os from "node:os";
import path from "node:path";
import { spawnSync } from "node:child_process";
import { fileURLToPath } from "node:url";
import { captureSettings, stageCaptureSettings } from "../capture-settings.mjs";

const config = () => ({
  format: "hisaab-capture-settings-v1",
  recoveryId: "dbabgqndqrfsjusljmmo",
  registryId: "656a2090-8e8a-440e-83a9-cf3127cc5a66",
  endpoint: "https://hisaab-control.jamalarain186.workers.dev",
  archiveKey: "a".repeat(64),
  revocationKey: "b".repeat(64),
  archiveToken: "c".repeat(64),
  b2: {
    accountId: "69a1f9a5824a",
    bucketId: "56292af1efb93aa5a822041a",
    keyId: "synthetic-writer",
    applicationKey: "synthetic-private-b2-key",
    prefix: "hisaab/dbabgqndqrfsjusljmmo/",
    expiresAt: Date.now() + 86400000,
  },
});
async function fixture(t) {
  const directory = await fs.mkdtemp(
    path.join(os.tmpdir(), "hisaab-capture-stage-"),
  );
  t.after(async () => {
    assert.ok(
      path.resolve(directory).startsWith(path.resolve(os.tmpdir()) + path.sep),
    );
    await fs.rm(directory, { recursive: true, force: true });
  });
  const rows = ["production", "preview"].map((target) => ({
    key: "HISAAB_ARCHIVE_DATABASE_PASSWORD",
    type: "sensitive",
    target: [target],
  }));
  let project = {
    id: "prj_S8JpvQdNyBIpr76eXEoup7l7ie7u",
    owner: { slug: "jimmythings" },
    rootDirectory: "recovery/job",
    nodeVersion: "24.x",
  };
  const calls = [];
  let loseAck;
  const run = async (args, value) => {
    if (args[0] === "project") return JSON.stringify(project);
    if (args[1] === "list") return JSON.stringify({ envs: rows });
    assert.equal(args[1], "add");
    assert.ok(!args.includes("--force") && !args.includes("--value"));
    assert.ok(!args.includes(value));
    const key = args[2], type = args[args.indexOf("--type") + 1];
    calls.push({ key, type });
    for (const target of args[args.indexOf("--environment") + 1].split(",")) {
      rows.push({
        key,
        type: type === "secret" ? "sensitive" : "plain",
        target: [target],
        ...(type === "config" ? { value } : {}),
      });
    }
    if (key === loseAck) {
      loseAck = undefined;
      throw Error("synthetic-private-provider-error");
    }
    return "{}";
  };
  return {
    directory,
    rows,
    calls,
    run,
    inspect: async () => {},
    wrongProject() {
      project = { ...project, id: "foreign" };
    },
    lose(key) {
      loseAck = key;
    },
  };
}

test("staging requires exact project/role-scoped material and cannot accept operator or database credentials", async (t) => {
  const f = await fixture(t), input = config();
  for (
    const changed of [
      { operatorPassword: "never-send" },
      { tokens: { operator: "never-send" } },
      { recoveryId: "foreign" },
      { b2: { ...input.b2, prefix: "other/" } },
      { b2: { ...input.b2, expiresAt: Date.now() - 1 } },
    ]
  ) {
    assert.throws(() => captureSettings({ ...input, ...changed }));
  }
  f.wrongProject();
  await assert.rejects(stageCaptureSettings(input, f));
  assert.equal(f.calls.length, 0);
});

test("staging sends secrets only over private stdin, preserves the owner password and keeps capture disabled", async (t) => {
  const f = await fixture(t), input = config();
  const result = await stageCaptureSettings(input, f);
  assert.equal(result.status, "capture-settings-staged");
  assert.equal(result.variablesAdded, 17);
  assert.equal(result.captureEnabled, false);
  assert.equal(result.deploymentRequested, false);
  assert.equal(result.databasePasswordRead, false);
  assert.ok(!f.calls.some((c) => c.key === "HISAAB_ARCHIVE_DATABASE_PASSWORD"));
  assert.ok(!JSON.stringify(result).includes(input.archiveKey));
  const before = f.calls.length;
  assert.equal((await stageCaptureSettings(input, f)).resumed, true);
  assert.equal(f.calls.length, before);
  await assert.rejects(
    stageCaptureSettings({ ...input, archiveKey: "d".repeat(64) }, f),
  );
});

test("lost creation acknowledgement reconciles the original intent without rewriting secrets", async (t) => {
  const f = await fixture(t), input = config();
  f.lose("HISAAB_SERVICE_BACKUP_KEY");
  await assert.rejects(stageCaptureSettings(input, f));
  assert.equal((await stageCaptureSettings(input, f)).resumed, true);
  assert.equal(
    f.calls.filter((c) => c.key === "HISAAB_SERVICE_BACKUP_KEY").length,
    1,
  );
});

test("missing owner Secret, unknown existing credentials, enabled capture and provider preflight failures stop staging", async (t) => {
  for (const fault of ["password", "unknown", "enabled", "preflight"]) {
    const f = await fixture(t), input = config();
    if (fault === "password") f.rows[0].type = "plain";
    if (fault === "unknown") {
      f.rows.push({
        key: "HISAAB_SERVICE_BACKUP_KEY",
        target: ["production"],
        type: "sensitive",
      });
    }
    if (fault === "enabled") {
      f.rows.push({
        key: "HISAAB_CAPTURE_ENABLED",
        target: ["production"],
        type: "plain",
        value: "true",
      });
    }
    if (fault === "preflight") {
      f.inspect = async () => {
        throw Error("synthetic-private-preflight");
      };
    }
    await assert.rejects(stageCaptureSettings(input, f));
    assert.equal(f.calls.length, 0);
  }
});

test("capture settings CLI never reflects malformed/oversized private material", () => {
  const marker = "synthetic-private-never-print";
  for (
    const input of [JSON.stringify({ secret: marker }), marker.repeat(1000)]
  ) {
    const result = spawnSync(process.execPath, [
      fileURLToPath(new URL("../capture-settings-cli.mjs", import.meta.url)),
      "--validate",
    ], { input, encoding: "utf8", timeout: 10000 });
    assert.ifError(result.error);
    assert.equal(result.status, 1);
    assert.equal(result.stderr, "");
    assert.ok(!result.stdout.includes(marker));
    assert.equal(JSON.parse(result.stdout).secretValuesIncluded, false);
  }
});
