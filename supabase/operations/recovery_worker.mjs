import fs from "node:fs/promises";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { setTimeout as delay } from "node:timers/promises";
import pg from "pg";
import {
  allocateRestoreEpoch,
  inspectArchive,
  recoveryPolicy,
  runBackup,
} from "./recovery_archive.mjs";
import { S3ArchiveStore } from "./s3_archive_store.mjs";
import { seal } from "./service_backup.mjs";

function storeFromEnvironment(signal) {
  return new S3ArchiveStore({
    bucket: process.env.HISAAB_ARCHIVE_BUCKET,
    endpoint: process.env.HISAAB_ARCHIVE_ENDPOINT || undefined,
    region: process.env.HISAAB_ARCHIVE_REGION,
    accessKeyId: process.env.HISAAB_ARCHIVE_ACCESS_KEY_ID,
    secretAccessKey: process.env.HISAAB_ARCHIVE_SECRET_ACCESS_KEY,
    signal,
  });
}

export async function execute(
  command,
  { output, signal, storeFactory = storeFromEnvironment } = {},
) {
  const store = storeFactory(
    AbortSignal.any([
      signal ?? new AbortController().signal,
      AbortSignal.timeout(120000),
    ]),
  );
  const options = {
    store,
    key: process.env.HISAAB_SERVICE_BACKUP_KEY,
    recoveryId: process.env.HISAAB_RECOVERY_ID,
  };
  let db;
  try {
    if (["health", "verify", "download", "allocate-epoch"].includes(command)) {
      const { snapshot, ...result } = await inspectArchive({
        ...options,
        full: command !== "health",
      });
      if (command === "allocate-epoch") {
        if (result.status === "overdue") {
          throw Error("Fresh checkpoint required.");
        }
        return {
          ...result,
          restoreEpoch: await allocateRestoreEpoch({ ...options, snapshot }),
        };
      }
      if (command === "download") {
        if (!output || result.status === "overdue") {
          throw Error("Fresh checkpoint and output path required.");
        }
        await fs.writeFile(output, seal(snapshot, options.key), {
          flag: "wx",
          mode: 0o600,
        });
      }
      return result;
    }
    if (command !== "backup" || !process.env.HISAAB_OPERATIONS_DB_URL) {
      throw Error("Invalid recovery command.");
    }
    db = new pg.Client({
      connectionString: process.env.HISAAB_OPERATIONS_DB_URL,
      ssl: { rejectUnauthorized: true },
      connectionTimeoutMillis: 15000,
      statement_timeout: 30000,
      query_timeout: 35000,
      application_name: "hisaab-recovery",
    });
    await db.connect();
    return await runBackup({ ...options, db });
  } finally {
    await db?.end();
    store.close();
  }
}

// Run under an always-on supervisor. An independent monitor must call health;
// this process cannot report its own death or provider/account loss.
export async function serve(
  {
    signal,
    run = () => execute("backup", { signal }),
    sleep = delay,
    report = (result) => console.log(JSON.stringify(result)),
  } = {},
) {
  let failures = 0;
  while (!signal?.aborted) {
    let wait;
    try {
      const result = await run();
      failures = 0;
      report({ event: "verified-checkpoint", ...result });
      wait = recoveryPolicy.intervalMs;
    } catch {
      failures++;
      // No database URL, key, provider response or financial data in diagnostics.
      report({ event: "backup-failed", failures });
      wait = Math.min(120000, 30000 * 2 ** Math.min(failures - 1, 2));
    }
    try {
      await sleep(wait, undefined, { signal });
    } catch (e) {
      if (signal?.aborted) return;
      throw e;
    }
  }
}

if (
  process.argv[1] &&
  path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)
) {
  const controller = new AbortController();
  process.once("SIGTERM", () => controller.abort());
  process.once("SIGINT", () => controller.abort());
  const [command, output] = process.argv.slice(2);
  try {
    if (command === "serve") await serve({ signal: controller.signal });
    else {
      const result = await execute(command, {
        output,
        signal: controller.signal,
      });
      console.log(JSON.stringify(result));
      if (result.status !== "healthy") {
        process.exitCode = result.status === "warning" ? 2 : 1;
      }
    }
  } catch {
    console.error(
      "Recovery check failed. Check protected configuration and independent archive access.",
    );
    process.exitCode = 1;
  }
}
