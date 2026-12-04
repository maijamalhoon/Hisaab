import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs/promises";
import path from "node:path";
import os from "node:os";
import { spawnSync } from "node:child_process";
import { fileURLToPath } from "node:url";

test(
  "Windows staging decrypts only existing scoped backup material; no DB credential and no provider contact",
  { skip: process.platform !== "win32" },
  async () => {
    const directory = await fs.mkdtemp(
      path.join(os.tmpdir(), "hisaab-scoped-stage-"),
    );
    try {
      const result = spawnSync("pwsh.exe", [
        "-NoProfile",
        "-NonInteractive",
        "-File",
        fileURLToPath(
          new URL("./capture-settings-windows.ps1", import.meta.url),
        ),
        fileURLToPath(new URL("../stage-capture.ps1", import.meta.url)),
      ], {
        encoding: "utf8",
        timeout: 20000,
        env: { ...process.env, LOCALAPPDATA: directory },
      });
      assert.ifError(result.error);
      assert.equal(result.status, 0, result.stderr);
      assert.ok(result.stdout.includes("PASS scoped DPAPI staging"));
      assert.ok(!result.stdout.includes("synthetic-private"));
    } finally {
      assert.ok(
        path.resolve(directory).startsWith(
          path.resolve(os.tmpdir()) + path.sep,
        ),
      );
      await fs.rm(directory, { recursive: true, force: true });
    }
  },
);
