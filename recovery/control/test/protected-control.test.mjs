import test from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { fileURLToPath } from "node:url";
import fs from "node:fs/promises";
import os from "node:os";
import path from "node:path";

test("protected control CLI never reflects invalid/oversized secret input", () => {
  const target = fileURLToPath(new URL("../protected-control.mjs", import.meta.url));
  const marker = "synthetic-private-material-never-print";
  for (const input of [JSON.stringify({ tokens: marker }), marker.repeat(400)]) {
    const result = spawnSync(process.execPath, [target, "prepare"], {
      input, encoding: "utf8", timeout: 10000,
    });
    assert.ifError(result.error);
    assert.equal(result.status, 1);
    assert.equal(result.stderr, "");
    assert.ok(!result.stdout.includes(marker));
    assert.deepEqual(JSON.parse(result.stdout), { status: "protected-control-failed", phase: "input" });
  }
});

test("Windows DPAPI control keys survive retry and corruption is preserved", {
  skip: process.platform !== "win32",
}, async () => {
  const temp = await fs.mkdtemp(path.join(os.tmpdir(), "hisaab-control-dpapi-"));
  const harness = fileURLToPath(new URL("./protected-control-harness.ps1", import.meta.url));
  const target = fileURLToPath(new URL("../protected-control.ps1", import.meta.url));
  try {
    const setup = spawnSync("pwsh.exe", ["-NoProfile", "-NonInteractive", "-File", harness, target], {
      encoding: "utf8", timeout: 20000, env: { ...process.env, LOCALAPPDATA: temp },
    });
    assert.ifError(setup.error);
    assert.equal(setup.status, 0, setup.stderr);
    const protectedFile = path.join(temp, "Hisaab", "Operations", "hisaab-control-v1.dpapi.json");
    const before = await fs.readFile(protectedFile);
    const retry = spawnSync("pwsh.exe", ["-NoProfile", "-NonInteractive", "-File", target, "-Action", "prepare"], {
      encoding: "utf8", timeout: 10000, env: { ...process.env, LOCALAPPDATA: temp },
    });
    assert.ifError(retry.error);
    assert.equal(retry.status, 1);
    assert.deepEqual(await fs.readFile(protectedFile), before);
    assert.ok(retry.stdout.includes("Existing keys are preserved"));
  } finally {
    assert.ok(path.resolve(temp).startsWith(path.resolve(os.tmpdir()) + path.sep));
    await fs.rm(temp, { recursive: true, force: true });
  }
});
