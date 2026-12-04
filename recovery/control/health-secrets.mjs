import { spawn } from "node:child_process";
import { fileURLToPath } from "node:url";
import { deriveHealthKey } from "./health.mjs";

export async function putSecret(name, value) {
  await new Promise((resolve, reject) => {
    const child = spawn(process.execPath, [
      fileURLToPath(
        new URL(
          "./node_modules/wrangler/bin/wrangler.js",
          import.meta.url,
        ),
      ),
      "secret",
      "put",
      name,
      "--profile",
      "hisaab",
    ], {
      cwd: fileURLToPath(new URL("./", import.meta.url)),
      stdio: ["pipe", "ignore", "ignore"],
      windowsHide: true,
      env: {
        ...process.env,
        WRANGLER_SEND_METRICS: "false",
        WRANGLER_LOG: "error",
        CLOUDFLARE_AUTH_USE_KEYRING: "true",
        NODE_OPTIONS: "",
        NODE_DEBUG: "",
      },
    });
    const timer = setTimeout(() => {
      child.kill();
      reject(Error("Health key staging failed."));
    }, 45000);
    child.on("error", () => {
      clearTimeout(timer);
      reject(Error("Health key staging failed."));
    });
    child.on("close", (code) => {
      clearTimeout(timer);
      code === 0 ? resolve() : reject(Error("Health key staging failed."));
    });
    child.stdin.on("error", () => {});
    child.stdin.end(value);
  });
}

export async function installHealthKey(config, { put = putSecret } = {}) {
  if (
    config.recoveryId !== "dbabgqndqrfsjusljmmo" ||
    config.registryId !== "656a2090-8e8a-440e-83a9-cf3127cc5a66" ||
    config.endpoint !== "https://hisaab-control.jamalarain186.workers.dev"
  ) {
    throw Error("Wrong health destination.");
  }
  const key = await deriveHealthKey(
    config.archiveKey,
    config.recoveryId,
    config.registryId,
  );
  await put("HISAAB_HEALTH_KEY", key);
  return {
    status: "health-key-staged",
    recoveryId: config.recoveryId,
    registryId: config.registryId,
    archiveKeySent: false,
    monitorActivationRequested: false,
    scheduleActivationRequested: false,
  };
}
