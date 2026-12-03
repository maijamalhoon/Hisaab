import test from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { fileURLToPath } from "node:url";
test("database preflight rejects malformed/foreign/oversized secret input without reflecting it", () => {
  const target = fileURLToPath(new URL("../prepare-database.mjs", import.meta.url));
  const secret = "synthetic-private-password-never-print";
  for (const input of [JSON.stringify({projectId:"other",password:secret}), secret.repeat(300)]) {
    const result = spawnSync(process.execPath,[target],{input,encoding:"utf8",timeout:10000});
    assert.ifError(result.error); assert.equal(result.status,1);
    assert.equal(result.stderr,""); assert.ok(!result.stdout.includes(secret));
    assert.deepEqual(JSON.parse(result.stdout),{status:"database-operator-preflight-failed",phase:"input",code:"invalid-input"});
  }
});
