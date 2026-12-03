import assert from "node:assert/strict";
import test from "node:test";
import { installHealthKey } from "../health-secrets.mjs";
import { deriveHealthKey } from "../health.mjs";

const config = {
  recoveryId: "dbabgqndqrfsjusljmmo",
  registryId: "656a2090-8e8a-440e-83a9-cf3127cc5a66",
  endpoint: "https://hisaab-control.jamalarain186.workers.dev",
  archiveKey: "a".repeat(64),
};

test("health staging sends only its purpose-derived key and cannot activate financial capture or monitoring", async () => {
  const calls = [];
  const result = await installHealthKey(config, {
    put: async (...args) => calls.push(args),
  });
  assert.deepEqual(calls, [[
    "HISAAB_HEALTH_KEY",
    await deriveHealthKey(
      config.archiveKey,
      config.recoveryId,
      config.registryId,
    ),
  ]]);
  assert.notEqual(calls[0][1], config.archiveKey);
  assert.equal(result.monitorActivationRequested, false);
  assert.equal(result.scheduleActivationRequested, false);
  assert.equal(result.archiveKeySent, false);
  assert.ok(!JSON.stringify(result).includes(calls[0][1]));
  for (
    const changed of [
      { recoveryId: "foreign-project" },
      { registryId: "wrong" },
      { endpoint: "https://foreign.workers.dev" },
      { archiveKey: "broken" },
    ]
  ) {
    await assert.rejects(installHealthKey({ ...config, ...changed }, {
      put: async () =>
        assert.fail("No secret may be forwarded for invalid identity"),
    }));
  }
});
