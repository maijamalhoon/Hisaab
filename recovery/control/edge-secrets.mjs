import { spawn } from "node:child_process";
import { createHash } from "node:crypto";
import path from "node:path";
import { fileURLToPath } from "node:url";

export function edgeSecretEnvironment(config) {
  if (
    config.recoveryId !== "dbabgqndqrfsjusljmmo" ||
    config.registryId !== "656a2090-8e8a-440e-83a9-cf3127cc5a66" ||
    config.endpoint !== "https://hisaab-control.jamalarain186.workers.dev" ||
    !/^[a-f0-9]{64}$/.test(config.tokens?.edge ?? "") ||
    !/^[a-f0-9]{64}$/.test(config.revocationKey ?? "") ||
    config.tokens.edge === config.revocationKey
  ) throw Error();
  return {
    HISAAB_JOURNAL_DRIVER: "d1",
    HISAAB_CONTROL_ENDPOINT: config.endpoint,
    HISAAB_CONTROL_REGISTRY_ID: config.registryId,
    HISAAB_RECOVERY_ID: config.recoveryId,
    HISAAB_JOURNAL_CONTROL_TOKEN: config.tokens.edge,
    HISAAB_REVOCATION_KEY: config.revocationKey,
  };
}

async function cli(args, env) {
  // Pinned official CLI reads its own existing authenticated credential store.
  // Values reach only config env(...) references, never argv or a plaintext file.
  const npm = path.join(
    path.dirname(process.execPath),
    "node_modules",
    "npm",
    "bin",
    "npm-cli.js",
  );
  return await new Promise((resolve, reject) => {
    const child = spawn(process.execPath, [
      npm,
      "exec",
      "--yes",
      "--package=supabase@3.5.0",
      "--",
      "supabase",
      ...args,
    ], {
      cwd: fileURLToPath(new URL("../../", import.meta.url)),
      env,
      windowsHide: true,
      stdio: ["ignore", "pipe", "pipe"],
    });
    let output = "", size = 0;
    const timer = setTimeout(() => {
      child.kill();
      reject(Error());
    }, 45000);
    const bounded = (chunk) => {
      size += chunk.length;
      if (size > 256 * 1024) {
        child.kill();
        reject(Error());
      }
    };
    child.stdout.on("data", (chunk) => {
      bounded(chunk);
      output += chunk.toString();
    });
    child.stderr.on("data", bounded);
    child.on("error", () => {
      clearTimeout(timer);
      reject(Error());
    });
    child.on("close", (code) => {
      clearTimeout(timer);
      code === 0 ? resolve(output) : reject(Error());
    });
  });
}

export async function installEdgeSecrets(
  config,
  { deploy = false, run = cli } = {},
) {
  const secrets = edgeSecretEnvironment(config);
  const env = {
    ...process.env,
    ...secrets,
    SUPABASE_TELEMETRY_DISABLED: "true",
  };
  delete env.NODE_DEBUG;
  delete env.NODE_OPTIONS;
  await run([
    "secrets",
    "set",
    `--remote=${config.recoveryId}`,
    "--yes",
    "--output-format",
    "json",
  ], env);
  // list exposes digests only. Verify every intended value, ignoring reserved
  // provider-managed keys and preserving unrelated existing project secrets.
  const listing = JSON.parse(
    await run([
      "secrets",
      "list",
      `--remote=${config.recoveryId}`,
      "--output-format",
      "json",
    ], env),
  );
  if (
    listing.target?.project_ref !== config.recoveryId ||
    !Array.isArray(listing.secrets)
  ) throw Error();
  for (const [name, value] of Object.entries(secrets)) {
    const sha256 = createHash("sha256").update(value).digest("hex");
    if (
      listing.secrets.filter((row) => row.name === name && row.value === sha256)
        .length !== 1
    ) throw Error();
  }
  let deployed;
  if (deploy) {
    await run([
      "functions",
      "deploy",
      "finance-sync",
      `--remote=${config.recoveryId}`,
      "--use-api",
      "--yes",
      "--output-format",
      "json",
    ], env);
    const functions = JSON.parse(
      await run([
        "functions",
        "list",
        `--remote=${config.recoveryId}`,
        "--output-format",
        "json",
      ], env),
    );
    const matches = functions.functions?.filter((f) =>
      f.slug === "finance-sync"
    );
    if (
      functions.target?.project_ref !== config.recoveryId ||
      matches?.length !== 1 || matches[0].verify_jwt !== true ||
      matches[0].status !== "ACTIVE"
    ) throw Error();
    const f = matches[0];
    deployed = {
      id: f.id,
      version: f.version,
      status: f.status,
      verifyJwt: f.verify_jwt,
      bundleSha256: f.ezbr_sha256,
    };
  }
  return {
    status: deploy
      ? "verified-edge-journal-deployment"
      : "edge-journal-secrets-installed",
    projectId: config.recoveryId,
    secretNames: Object.keys(secrets),
    digestsVerified: true,
    operatorDatabaseCredentialSent: false,
    ...(deployed ? { function: deployed } : {}),
  };
}
