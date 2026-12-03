import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import test from "node:test";
import { Miniflare, convertV4MiniflareOptions } from "miniflare";

test("workerd D1: missing registry, role scope, CAS and immutable revocations", async () => {
  const recoveryId = "synthetic-runtime";
  const registryId = "00000000-0000-4000-8000-000000000001";
  const tokens = Object.fromEntries(["edge", "archive", "monitor", "operator"]
    .map((role, i) => [role, String(i + 1).repeat(64)]));
  const mf = new Miniflare(convertV4MiniflareOptions({
    modules: true,
    scriptPath: fileURLToPath(new URL("../worker.mjs", import.meta.url)),
    compatibilityDate: "2026-12-03",
    cf: false,
    d1Databases: ["CONTROL_DB"],
    bindings: {
      HISAAB_RECOVERY_ID: recoveryId,
      HISAAB_REGISTRY_ID: registryId,
      HISAAB_ROLE_HASHES: JSON.stringify(Object.fromEntries(Object.entries(tokens)
        .map(([role, token]) => [role, createHash("sha256").update(token).digest("hex")]))),
    },
  }));
  try {
    const db = await mf.getD1Database("CONTROL_DB");
    const request = (operation, input = {}, role = "archive", registry = registryId) =>
      mf.dispatchFetch(`https://control.example/v1/${operation}`, {
        method: "POST",
        headers: {
          authorization: `Hisaab ${role}:${tokens[role]}`,
          "content-type": "application/json",
          "x-hisaab-recovery-id": recoveryId,
          "x-hisaab-registry-id": registry,
        },
        body: JSON.stringify(input),
      });
    assert.equal((await request("inspect")).status, 503);
    const schema = readFileSync(new URL("../schema.sql", import.meta.url), "utf8");
    for (const statement of schema.trim().split(/;\r?\n\s*\r?\n/)) {
      await db.prepare(statement).run();
    }
    assert.equal((await request("inspect")).status, 503);
    await db.prepare("INSERT INTO control_registry VALUES (1,1,?,?)")
      .bind(recoveryId, registryId).run();
    assert.equal((await request("inspect")).status, 200);
    const key = `hisaab/${recoveryId}/latest.hisaab-service`;
    const value = Buffer.from("synthetic ciphertext only").toString("base64");
    assert.equal((await request("read", { key })).status, 404);
    assert.equal((await request("read", { key }, "archive", "00000000-0000-4000-8000-000000000002")).status, 503);
    assert.equal((await request("create", { key, value }, "monitor")).status, 403);
    const created = await request("create", { key, value });
    assert.equal(created.status, 200);
    const { etag } = await created.json();
    const races = await Promise.all(Array.from({ length: 4 }, () =>
      request("cas", { key, value, etag })));
    assert.deepEqual(races.map(r => r.status).sort(), [200, 412, 412, 412]);
    const revoke = `hisaab/${recoveryId}/revocations/${"a".repeat(64)}.hisaab-service`;
    assert.equal((await request("create", { key: revoke, value }, "edge")).status, 200);
    await assert.rejects(db.prepare("DELETE FROM control_records WHERE key = ?").bind(revoke).run());
    await assert.rejects(db.prepare("UPDATE control_registry SET registry_id = ?").bind(registryId).run());
    const listing = await request("list", { prefix: `hisaab/${recoveryId}/revocations/` }, "monitor");
    assert.equal(listing.status, 200);
    assert.deepEqual((await listing.json()).keys, [revoke]);
    const reference = "hisaab/" + recoveryId + "/archive-refs/1796292000000-" +
      "a".repeat(64) + ".hisaab-service";
    const refCreated = await request("create", { key: reference, value });
    assert.equal(refCreated.status, 200);
    const ref = await refCreated.json();
    assert.equal((await request("read", { key: reference }, "monitor")).status, 200);
    assert.equal((await request("remove", { key: reference, etag: ref.etag })).status, 200);
  } finally {
    await mf.dispose();
  }
});
