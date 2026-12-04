import assert from "node:assert/strict";
import fs from "node:fs/promises";
import path from "node:path";
import { fileURLToPath } from "node:url";
import test from "node:test";
import { build } from "esbuild";
import { deploymentBoundary } from "../deployment-inputs.mjs";

const repository = fileURLToPath(new URL("../../../", import.meta.url));
const rules = await fs.readFile(path.join(repository, ".vercelignore"), "utf8");
const bundle = (boundary) =>
  build({
    absWorkingDir: path.join(repository, "recovery/job"),
    entryPoints: ["src/capture.mjs"],
    bundle: true,
    platform: "node",
    target: "node24",
    format: "esm",
    packages: "external",
    write: false,
    logLevel: "silent",
    plugins: [boundary.plugin],
  });

test("the complete private capture dependency graph builds through the shipping filter; an excluded dependency fails", async () => {
  const output = await bundle(deploymentBoundary(repository, rules));
  assert.ok(output.outputFiles[0].contents.length > 0);
  // Negative control recreates the observed deployment-only missing module.
  await assert.rejects(
    bundle(
      deploymentBoundary(
        repository,
        rules + "\n/recovery/control/health.mjs\n",
      ),
    ),
    /Private deployment excludes required source/,
  );
});

test("the deployment boundary ships its pinned build inputs/CA but excludes operator tools, private records and unrelated apps", () => {
  const boundary = deploymentBoundary(repository, rules);
  for (
    const required of [
      "recovery/job/build.mjs",
      "recovery/job/deployment-inputs.mjs",
      "recovery/job/package.json",
      "recovery/job/package-lock.json",
      "recovery/job/vercel.json",
      "supabase/operations/certificates/supabase-prod-ca-2021.crt",
    ]
  ) {
    boundary.assertIncluded(path.join(repository, required));
  }
  for (
    const excluded of [
      "supabase/operations/prepare-database.mjs",
      "supabase/operations/prepare-archive-database.mjs",
      "supabase/operations/archive_worker_access.mjs",
      "recovery/job/capture-settings.mjs",
      "recovery/job/capture-settings-cli.mjs",
      "recovery/job/stage-capture.ps1",
      "recovery/job/read-capture-config.mjs",
      "recovery/job/rehearse-capture.mjs",
      "supabase/operations/restore_verification.mjs",
      "supabase/operations/checkpoint-database.mjs",
      "recovery/control/protected-control.mjs",
      "recovery/control/health-secrets.mjs",
      "recovery/control/worker.mjs",
      "recovery/job/private.dpapi.json",
      "recovery/job/private.receipt.json",
      "recovery/job/private.hisaab-service",
      "recovery/job/.env.runtime",
      "recovery/job/node_modules/private/index.mjs",
      "recovery/job/test/capture.test.mjs",
      "artifacts/Hisaab-0.2.0-owner-qa.apk",
      "site/index.html",
      "app/lib/main.dart",
    ]
  ) {
    assert.equal(boundary.ignores(excluded), true, excluded);
  }
  assert.throws(
    () =>
      boundary.assertIncluded(path.resolve(repository, "../outside-key.mjs")),
    /outside/,
  );
});
