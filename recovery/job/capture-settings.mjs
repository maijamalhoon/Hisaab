import { spawn } from "node:child_process";
import path from "node:path";
import fs from "node:fs/promises";
import { createHash } from "node:crypto";
import { fileURLToPath } from "node:url";
import { B2ArchiveVersions } from "../../supabase/operations/b2_archive_versions.mjs";
import { D1ControlStore } from "../../supabase/functions/_shared/d1_control_store.mjs";
import { RevocationJournal } from "../../supabase/functions/_shared/revocation_journal.mjs";

const project = "prj_S8JpvQdNyBIpr76eXEoup7l7ie7u", scope = "jimmythings";
const recoveryId = "dbabgqndqrfsjusljmmo";
const registryId = "656a2090-8e8a-440e-83a9-cf3127cc5a66";
const endpoint = "https://hisaab-control.jamalarain186.workers.dev";
const fail = () => {
  throw Error("Capture settings unavailable.");
};
const digest = (value) => createHash("sha256").update(value).digest("hex");

export function captureSettings(config, now = Date.now()) {
  const fields = [
    "format",
    "recoveryId",
    "registryId",
    "endpoint",
    "archiveKey",
    "revocationKey",
    "archiveToken",
    "b2",
  ];
  if (
    !config || Object.keys(config).sort().join() !== fields.sort().join() ||
    config.format !== "hisaab-capture-settings-v1" ||
    config.recoveryId !== recoveryId ||
    config.registryId !== registryId || config.endpoint !== endpoint ||
    [config.archiveKey, config.revocationKey, config.archiveToken].some((v) =>
      !/^[a-f0-9]{64}$/.test(v ?? "")
    ) ||
    new Set([config.archiveKey, config.revocationKey, config.archiveToken])
        .size !== 3
  ) fail();
  const b2 = config.b2;
  if (
    !b2 ||
    Object.keys(b2).sort().join() !==
      [
        "accountId",
        "bucketId",
        "keyId",
        "applicationKey",
        "prefix",
        "expiresAt",
      ].sort().join() ||
    b2.accountId !== "69a1f9a5824a" ||
    b2.bucketId !== "56292af1efb93aa5a822041a" ||
    b2.prefix !== `hisaab/${recoveryId}/` ||
    !/^[a-zA-Z0-9_-]{1,250}$/.test(b2.keyId ?? "") ||
    !/^[!-~]{16,250}$/.test(b2.applicationKey ?? "") ||
    /:/.test(b2.applicationKey) ||
    !Number.isSafeInteger(b2.expiresAt) || b2.expiresAt <= now ||
    b2.expiresAt > now + 90 * 86400000
  ) fail();
  return {
    config: {
      HISAAB_CAPTURE_ENABLED: "false",
      HISAAB_RECOVERY_ID: recoveryId,
      HISAAB_CONTROL_REGISTRY_ID: registryId,
      HISAAB_CONTROL_ENDPOINT: endpoint,
      HISAAB_ARCHIVE_DRIVER: "b2-d1",
      HISAAB_JOURNAL_DRIVER: "d1",
      HISAAB_B2_MODE: "writer",
      HISAAB_B2_ACCOUNT_ID: b2.accountId,
      HISAAB_B2_BUCKET_ID: b2.bucketId,
      HISAAB_B2_KEY_ID: b2.keyId,
      HISAAB_ARCHIVE_CONTROL_ROLE: "archive",
      HISAAB_JOURNAL_CONTROL_ROLE: "archive",
    },
    secret: {
      HISAAB_SERVICE_BACKUP_KEY: config.archiveKey,
      HISAAB_REVOCATION_KEY: config.revocationKey,
      HISAAB_ARCHIVE_CONTROL_TOKEN: config.archiveToken,
      HISAAB_JOURNAL_CONTROL_TOKEN: config.archiveToken,
      HISAAB_B2_APPLICATION_KEY: b2.applicationKey,
    },
  };
}

async function cli(args, input) {
  const npm = path.join(
    path.dirname(process.execPath),
    "node_modules/npm/bin/npm-cli.js",
  );
  return new Promise((resolve, reject) => {
    const child = spawn(process.execPath, [
      npm,
      "exec",
      "--yes",
      "--package=vercel@68.4.0",
      "--",
      "vercel",
      ...args,
      "--scope",
      scope,
      "--json",
    ], {
      cwd: fileURLToPath(new URL("../../", import.meta.url)),
      windowsHide: true,
      stdio: ["pipe", "pipe", "pipe"],
      env: { ...process.env, NODE_OPTIONS: "", NODE_DEBUG: "", NO_COLOR: "1" },
    });
    let output = "", size = 0, stopped = false;
    const stop = () => {
      stopped = true;
      child.kill();
    };
    const timer = setTimeout(stop, 45000);
    const bound = (chunk) => {
      size += chunk.length;
      if (size > 1024 * 1024) stop();
    };
    child.stdout.on("data", (chunk) => {
      bound(chunk);
      if (!stopped) output += chunk.toString();
    });
    child.stderr.on("data", bound);
    child.stdin.on("error", () => {});
    child.on("error", () => {
      clearTimeout(timer);
      reject(Error("Capture provider operation failed."));
    });
    child.on("close", (code) => {
      clearTimeout(timer);
      !stopped && code === 0
        ? resolve(output)
        : reject(Error("Capture provider operation failed."));
    });
    child.stdin.end(input);
  });
}

async function preflight(config) {
  const b2 = new B2ArchiveVersions({
    accountId: config.b2.accountId,
    bucketId: config.b2.bucketId,
    applicationKeyId: config.b2.keyId,
    applicationKey: config.b2.applicationKey,
    recoveryId,
    mode: "writer",
    signal: AbortSignal.timeout(30000),
  });
  const control = new D1ControlStore({
    endpoint,
    recoveryId,
    registryId,
    role: "archive",
    token: config.archiveToken,
    signal: AbortSignal.timeout(30000),
  });
  try {
    await b2.inspect();
    await control.assertSafeStorage();
    await new RevocationJournal({
      store: control,
      recoveryId,
      key: config.revocationKey,
    }).export();
  } finally {
    b2.close();
    control.close();
  }
}

const records = (rows, key, target) =>
  rows.filter((row) =>
    row.key === key && !row.gitBranch && row.target?.includes(target)
  );
function assertPassword(rows) {
  for (const target of ["production", "preview"]) {
    const found = records(rows, "HISAAB_ARCHIVE_DATABASE_PASSWORD", target);
    if (
      found.length !== 1 || found[0].type !== "sensitive" ||
      records(rows, "HISAAB_OPERATIONS_DB_URL", target).length
    ) fail();
  }
}

// Values reach only private CLI stdin. No DB password, DB operator credential,
// checkpoint key, operator/Edge/monitor token, billing or deployment action.
export async function stageCaptureSettings(
  config,
  {
    directory,
    run = cli,
    inspect = preflight,
    now = Date.now(),
    observe = () => {},
  } = {},
) {
  const settings = captureSettings(config, now);
  if (
    !path.isAbsolute(directory ?? "") ||
    (await fs.lstat(directory)).isSymbolicLink()
  ) fail();
  observe("project");
  const metadata = JSON.parse(await run(["project", "inspect", project]));
  if (
    metadata.id !== project || metadata.owner?.slug !== scope ||
    metadata.rootDirectory !== "recovery/job" || metadata.nodeVersion !== "24.x"
  ) fail();
  let rows = JSON.parse(await run(["env", "list", "--project", project])).envs;
  if (!Array.isArray(rows)) fail();
  observe("owner-password");
  assertPassword(rows);
  observe("provider-preflight");
  await inspect(config);
  const fingerprints = Object.fromEntries(
    Object.entries({ ...settings.config, ...settings.secret }).map((
      [key, value],
    ) => [key, digest(value)]),
  );
  const identity = {
    format: "hisaab-capture-settings-intent-v1",
    project,
    scope,
    recoveryId,
    registryId,
    fingerprints,
  };
  observe("intent");
  const intent = path.join(directory, "capture-settings.intent.json");
  let resumed = false;
  try {
    const stat = await fs.lstat(intent);
    if (stat.isSymbolicLink() || stat.size > 16384) fail();
    if (
      JSON.stringify(JSON.parse(await fs.readFile(intent, "utf8"))) !==
        JSON.stringify(identity)
    ) fail();
    resumed = true;
  } catch (error) {
    if (error.code !== "ENOENT") throw error;
    if (
      Object.keys(settings.secret).some((key) =>
        ["production", "preview"].some((target) =>
          records(rows, key, target).length
        )
      )
    ) fail();
    const file = await fs.open(intent, "wx", 0o600);
    try {
      await file.writeFile(JSON.stringify(identity));
      await file.sync();
    } finally {
      await file.close();
    }
  }
  let added = 0;
  for (const [type, values] of Object.entries(settings)) {
    for (const [key, value] of Object.entries(values)) {
      const missing = [];
      for (const target of ["production", "preview"]) {
        const found = records(rows, key, target);
        if (!found.length) missing.push(target);
        else if (
          found.length !== 1 ||
          found[0].type !== (type === "secret" ? "sensitive" : "plain") ||
          (type === "config" && found[0].value !== value)
        ) fail();
      }
      if (missing.length) {
        observe(`stage:${key}`);
        await run([
          "env",
          "add",
          key,
          "--project",
          project,
          "--environment",
          missing.join(","),
          "--type",
          type,
          "--yes",
        ], value);
        added++;
      }
    }
  }
  observe("readback");
  rows = JSON.parse(await run(["env", "list", "--project", project])).envs;
  if (!Array.isArray(rows)) fail();
  assertPassword(rows);
  for (const [type, values] of Object.entries(settings)) {
    for (const [key, value] of Object.entries(values)) {
      for (const target of ["production", "preview"]) {
        const found = records(rows, key, target);
        if (
          found.length !== 1 ||
          found[0].type !== (type === "secret" ? "sensitive" : "plain") ||
          (type === "config" && found[0].value !== value)
        ) {
          fail();
        }
      }
    }
  }
  const result = {
    status: "capture-settings-staged",
    project,
    scope,
    resumed,
    variablesAdded: added,
    secretValuesReadBack: false,
    databasePasswordRead: false,
    operatorCredentialsSent: false,
    captureEnabled: false,
    deploymentRequested: false,
    scheduleActivated: false,
    financialDataUploaded: false,
  };
  const receipt = path.join(directory, "capture-settings.receipt.json");
  if (
    await fs.lstat(receipt).then((stat) => stat.isSymbolicLink()).catch(
      (error) => {
        if (error.code !== "ENOENT") throw error;
        return false;
      },
    )
  ) fail();
  await fs.writeFile(receipt, JSON.stringify(result, null, 2));
  return result;
}
