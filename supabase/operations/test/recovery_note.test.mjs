import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs/promises";
import os from "node:os";
import path from "node:path";
import { spawnSync } from "node:child_process";
import { fileURLToPath } from "node:url";

test(
  "Windows recovery-note keys survive retry/corruption and redirected reveal is always denied",
  {
    skip: process.platform !== "win32",
  },
  async () => {
    const temp = await fs.mkdtemp(path.join(os.tmpdir(), "hisaab-note-dpapi-"));
    const directory = path.join(temp, "Hisaab", "Operations");
    const target = fileURLToPath(
      new URL("../recovery-note.ps1", import.meta.url),
    );
    const invoke = (args) =>
      spawnSync(
        "pwsh.exe",
        ["-NoProfile", "-NonInteractive", "-File", ...args],
        {
          encoding: "utf8",
          timeout: 15000,
          env: { ...process.env, LOCALAPPDATA: temp },
        },
      );
    try {
      const setup = invoke([
        fileURLToPath(new URL("./recovery_note_harness.ps1", import.meta.url)),
        directory,
      ]);
      assert.ifError(setup.error);
      assert.equal(setup.status, 0, setup.stderr);
      const first = invoke([target, "-Action", "Prepare"]);
      assert.ifError(first.error);
      assert.equal(first.status, 0, first.stdout);
      const file = path.join(
        directory,
        "hisaab-service-archive-key-v1.dpapi.json",
      );
      const before = await fs.readFile(file);
      assert.equal(invoke([target, "-Action", "Prepare"]).status, 0);
      assert.deepEqual(await fs.readFile(file), before);
      const receipt = path.join(directory, "owner-recovery-note.receipt.json");
      const forged = JSON.stringify({
        format: "hisaab-owner-recovery-note-receipt-v1",
        projectId: "dbabgqndqrfsjusljmmo",
        registryId: "656a2090-8e8a-440e-83a9-cf3127cc5a66",
        status: "owner-note-readback-verified",
        noteSha256: "0".repeat(64),
        independentSaveOwnerAttested: true,
        verifiedAt: new Date().toISOString(),
      });
      await fs.writeFile(receipt, forged);
      assert.equal(invoke([target, "-Action", "VerifyReceipt"]).status, 1);
      assert.equal(await fs.readFile(receipt, "utf8"), forged);
      for (const action of ["SaveAndVerify", "VerifySavedNote"]) {
        const reveal = invoke([target, "-Action", action]);
        assert.equal(reveal.status, 1);
        assert.ok(!reveal.stdout.includes("a".repeat(64)));
        assert.ok(!reveal.stdout.includes("b".repeat(64)));
        assert.equal(reveal.stderr, "");
      }
      assert.deepEqual(await fs.readFile(file), before);
      await fs.writeFile(
        file,
        '{"format":"hisaab-service-archive-key-dpapi-v1","keyDpapi":"corrupt"}',
      );
      const corrupt = await fs.readFile(file);
      assert.equal(invoke([target, "-Action", "Prepare"]).status, 1);
      assert.deepEqual(await fs.readFile(file), corrupt);
      assert.equal(await fs.readFile(receipt, "utf8"), forged);
    } finally {
      assert.equal(path.dirname(path.resolve(temp)), path.resolve(os.tmpdir()));
      assert.ok(path.basename(temp).startsWith("hisaab-note-dpapi-"));
      await fs.rm(temp, { recursive: true, force: true });
    }
  },
);

test(
  "owner note validation accepts whole copied blocks and refuses partial keys without returning private text",
  {
    skip: process.platform !== "win32",
  },
  () => {
    const result = spawnSync("pwsh.exe", [
      "-NoProfile",
      "-NonInteractive",
      "-File",
      fileURLToPath(
        new URL("./recovery_note_validation_harness.ps1", import.meta.url),
      ),
      fileURLToPath(
        new URL("../recovery-note-validation.ps1", import.meta.url),
      ),
    ], { encoding: "utf8", timeout: 10000 });
    assert.ifError(result.error);
    assert.equal(result.status, 0, result.stderr);
    assert.equal(
      result.stdout.trim(),
      "PASS full-note formatting, partial-copy refusal and redacted mismatch results",
    );
    assert.equal(result.stderr, "");
  },
);
