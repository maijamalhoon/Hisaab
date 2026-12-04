import test from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import fs from "node:fs/promises";
import path from "node:path";
import os from "node:os";
import { fileURLToPath } from "node:url";

test(
  "Windows SMTP credentials stay DPAPI protected; redirected capture, header injection and replacement/corruption are rejected",
  {
    skip: process.platform !== "win32",
  },
  async () => {
    const temp = await fs.mkdtemp(
      path.join(os.tmpdir(), "hisaab-health-smtp-"),
    );
    try {
      const result = spawnSync("pwsh.exe", [
        "-NoProfile",
        "-NonInteractive",
        "-File",
        fileURLToPath(new URL("./health_smtp_harness.ps1", import.meta.url)),
        fileURLToPath(new URL("../prepare-health-smtp.ps1", import.meta.url)),
      ], {
        encoding: "utf8",
        timeout: 20000,
        env: { ...process.env, LOCALAPPDATA: temp },
      });
      assert.ifError(result.error);
      assert.equal(result.status, 0, result.stderr);
      assert.ok(result.stdout.includes("PASS protected SMTP"));
      assert.ok(!result.stdout.includes("xsmtpsib-"));
    } finally {
      assert.ok(
        path.resolve(temp).startsWith(path.resolve(os.tmpdir()) + path.sep),
      );
      await fs.rm(temp, { recursive: true, force: true });
    }
  },
);
