import test from "node:test";
import assert from "node:assert/strict";
import { edgeSecretEnvironment, installEdgeSecrets } from "../edge-secrets.mjs";
import { createHash } from "node:crypto";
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

test("private Edge deployment preserves scoped settings and requires live JWT verification", async () => {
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
  const secrets = edgeSecretEnvironment(config), calls = [];
  let verifyJwt = true;
  const run = async (args, env) => {
    calls.push(args);
    for (const [name, value] of Object.entries(secrets)) {
      assert.equal(env[name], value);
    }
    assert.ok(!args.some((a) => a.includes(config.tokens.edge)));
    if (args[0] === "secrets" && args[1] === "list") {
      return JSON.stringify({
        target: { project_ref: config.recoveryId },
        secrets: Object.entries(secrets).map(([name, value]) => ({
          name,
          value: createHash("sha256").update(value).digest("hex"),
        })),
      });
    }
    if (args[0] === "functions" && args[1] === "list") {
      return JSON.stringify({
        target: { project_ref: config.recoveryId },
        functions: [{
          slug: "finance-sync",
          id: "synthetic-function",
          version: 2,
          status: "ACTIVE",
          verify_jwt: verifyJwt,
          ezbr_sha256: "f".repeat(64),
        }],
      });
    }
    return "{}";
  };
  const result = await installEdgeSecrets(config, { deploy: true, run });
  assert.equal(result.function.verifyJwt, true);
  assert.equal(result.function.version, 2);
  assert.deepEqual(calls.map((a) => a.slice(0, 2)), [
    ["secrets", "set"],
    ["secrets", "list"],
    ["functions", "deploy"],
    ["functions", "list"],
  ]);
  assert.ok(calls[2].includes("finance-sync"));
  assert.ok(
    !calls[2].includes("--no-verify-jwt") && !calls[2].includes("--prune"),
  );
  assert.ok(!JSON.stringify(result).includes(config.tokens.edge));
  verifyJwt = false;
  await assert.rejects(installEdgeSecrets(config, { deploy: true, run }));
});
