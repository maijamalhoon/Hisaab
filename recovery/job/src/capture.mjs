import { setTimeout as delay } from "node:timers/promises";
import { execute } from "../../../supabase/operations/recovery_worker.mjs";
import {
  archiveDatabaseConnectionString,
  databaseConnectionOptions,
} from "../../../supabase/operations/database_tls.mjs";

export function validateCaptureConfiguration(env) {
  let database;
  let connectionString;
  try {
    connectionString = archiveDatabaseConnectionString(env);
    database = new URL(connectionString);
  } catch {
    throw Error("Capture configuration is not ready.");
  }
  const direct = database.hostname === "db.dbabgqndqrfsjusljmmo.supabase.co" &&
    decodeURIComponent(database.username) === "hisaab_archive_worker";
  const pooler =
    database.hostname === "aws-0-ap-northeast-2.pooler.supabase.com" &&
    decodeURIComponent(database.username) ===
      "hisaab_archive_worker.dbabgqndqrfsjusljmmo";
  if (
    !["postgres:", "postgresql:"].includes(database.protocol) ||
    !(direct || pooler) || !database.password || database.hash ||
    database.pathname !== "/postgres" ||
    !["", "5432"].includes(database.port) ||
    (database.searchParams.has("sslmode") &&
      database.searchParams.get("sslmode") !== "verify-full")
  ) {
    throw Error("Capture configuration is not ready.");
  }
  if (
    env.HISAAB_CAPTURE_ENABLED !== "true" ||
    env.HISAAB_RECOVERY_ID !== "dbabgqndqrfsjusljmmo" ||
    env.HISAAB_CONTROL_REGISTRY_ID !== "656a2090-8e8a-440e-83a9-cf3127cc5a66" ||
    env.HISAAB_CONTROL_ENDPOINT !==
      "https://hisaab-control.jamalarain186.workers.dev" ||
    env.HISAAB_B2_ACCOUNT_ID !== "69a1f9a5824a" ||
    env.HISAAB_B2_BUCKET_ID !== "56292af1efb93aa5a822041a" ||
    env.HISAAB_ARCHIVE_DRIVER !== "b2-d1" ||
    env.HISAAB_JOURNAL_DRIVER !== "d1" ||
    env.HISAAB_B2_MODE !== "writer" ||
    (env.HISAAB_ARCHIVE_CONTROL_ROLE ?? "archive") !== "archive" ||
    (env.HISAAB_JOURNAL_CONTROL_ROLE ?? "archive") !== "archive" ||
    !env.HISAAB_B2_KEY_ID || !env.HISAAB_B2_APPLICATION_KEY ||
    [
      "HISAAB_ARCHIVE_CONTROL_TOKEN",
      "HISAAB_JOURNAL_CONTROL_TOKEN",
      "HISAAB_SERVICE_BACKUP_KEY",
      "HISAAB_REVOCATION_KEY",
    ]
      .some((name) => !/^[a-f0-9]{64}$/.test(env[name] ?? "")) ||
    env.HISAAB_SERVICE_BACKUP_KEY === env.HISAAB_REVOCATION_KEY
  ) {
    throw Error("Capture configuration is not ready.");
  }
  databaseConnectionOptions(connectionString);
}

// Schedules does not retry function failures. The complete invocation is bounded
// below the 300-second function limit. Each attempt has its own linked timeout;
// retries re-read current state/control and retain all original operation IDs.
export async function runScheduledCapture(metadata, {
  env = process.env,
  run = (signal) => execute("backup", { signal }),
  sleep = delay,
  signal = new AbortController().signal,
  attemptTimeoutMs = 55000,
  report = (value) => console.log(JSON.stringify(value)),
} = {}) {
  validateCaptureConfiguration(env);
  if (
    !Number.isInteger(attemptTimeoutMs) || attemptTimeoutMs < 1 ||
    attemptTimeoutMs > 55000
  ) {
    throw Error("Capture timeout is invalid.");
  }
  if (
    metadata?.name !== "hisaab-archive-capture" ||
    metadata.namespace !== "default" ||
    !(metadata.scheduledAt instanceof Date) ||
    !Number.isFinite(metadata.scheduledAt.getTime()) ||
    typeof metadata.executionId !== "string" ||
    !/^[A-Za-z0-9_-]{1,200}$/.test(metadata.executionId)
  ) {
    throw Error("Capture schedule is invalid.");
  }
  const overall = AbortSignal.any([signal, AbortSignal.timeout(275000)]);
  for (let attempt = 1; attempt <= 3; attempt++) {
    overall.throwIfAborted();
    try {
      const attemptSignal = AbortSignal.any([
        overall,
        AbortSignal.timeout(attemptTimeoutMs),
      ]);
      const result = await run(attemptSignal);
      attemptSignal.throwIfAborted();
      if (result?.status !== "healthy") throw Error();
      // Only fixed diagnostics: no provider error, secret, owner or record data.
      report({ event: "verified-checkpoint", attempt });
      return;
    } catch {
      if (attempt === 3 || overall.aborted) break;
      report({ event: "capture-retry", attempt });
      await sleep(attempt * 30000, undefined, { signal: overall });
    }
  }
  throw Error("Scheduled recovery capture failed.");
}
