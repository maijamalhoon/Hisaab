import test from "node:test";
import assert from "node:assert/strict";
import { edgeSecretEnvironment } from "../edge-secrets.mjs";
test("Edge provisioning binds the exact project and forwards only its scoped role and journal key", () => {
  const config = {
    recoveryId: "dbabgqndqrfsjusljmmo",
    registryId: "656a2090-8e8a-440e-83a9-cf3127cc5a66",
    endpoint: "https://hisaab-control.jamalarain186.workers.dev",
    revocationKey: "a".repeat(64),
    tokens: {
      edge: "b".repeat(64),
      archive: "c".repeat(64),
      operator: "d".repeat(64),
      monitor: "e".repeat(64),
    },
  };
  const env = edgeSecretEnvironment(config);
  assert.equal(Object.keys(env).length, 6);
  assert.equal(env.HISAAB_JOURNAL_CONTROL_TOKEN, config.tokens.edge);
  for (const role of ["archive", "operator", "monitor"]) {
    assert.ok(!Object.values(env).includes(config.tokens[role]));
  }
  assert.throws(() =>
    edgeSecretEnvironment({ ...config, recoveryId: "other" })
  );
  assert.throws(() =>
    edgeSecretEnvironment({ ...config, endpoint: "https://foreign.example" })
  );
  assert.throws(() =>
    edgeSecretEnvironment({ ...config, revocationKey: config.tokens.edge })
  );
});
