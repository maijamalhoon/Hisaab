import fs from "node:fs/promises";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { setTimeout as delay } from "node:timers/promises";
import pg from "pg";
import { archiveDatabaseConnectionString, databaseConnectionOptions } from "./database_tls.mjs";
import {
  allocateRestoreEpoch,
  inspectArchive,
  recoveryPolicy,
  runBackup,
} from "./recovery_archive.mjs";
import { S3ArchiveStore } from "./s3_archive_store.mjs";
import { B2ArchiveVersions } from "./b2_archive_versions.mjs";
import { B2D1ArchiveStore } from "./b2_d1_archive_store.mjs";
import { D1ControlStore } from "../functions/_shared/d1_control_store.mjs";
import { checkpointAge, recoveryPointAge, seal } from "./service_backup.mjs";
import { RevocationJournal } from "../functions/_shared/revocation_journal.mjs";
import { publishRecoveryHealth } from "./recovery_health.mjs";

function storeFromEnvironment(signal, purpose = "ARCHIVE") {
  if (purpose === "JOURNAL") {
    const driver = process.env.HISAAB_JOURNAL_DRIVER ?? "s3";
    if (driver === "d1") {
      return new D1ControlStore({
        endpoint: process.env.HISAAB_CONTROL_ENDPOINT,
        role: process.env.HISAAB_JOURNAL_CONTROL_ROLE ?? "archive",
        token: process.env.HISAAB_JOURNAL_CONTROL_TOKEN,
        recoveryId: process.env.HISAAB_RECOVERY_ID,
        registryId: process.env.HISAAB_CONTROL_REGISTRY_ID,
        signal,
      });
    }
    if (driver !== "s3") throw Error("Unsupported journal driver");
  }
  if (purpose === "ARCHIVE") {
    const driver = process.env.HISAAB_ARCHIVE_DRIVER ?? "s3";
    if (driver === "b2-d1") {
      return new B2D1ArchiveStore({
        b2: new B2ArchiveVersions({
          accountId: process.env.HISAAB_B2_ACCOUNT_ID,
          bucketId: process.env.HISAAB_B2_BUCKET_ID,
          applicationKeyId: process.env.HISAAB_B2_KEY_ID,
          applicationKey: process.env.HISAAB_B2_APPLICATION_KEY,
          recoveryId: process.env.HISAAB_RECOVERY_ID,
          mode: process.env.HISAAB_B2_MODE ?? "reader",
          signal,
        }),
        control: new D1ControlStore({
          endpoint: process.env.HISAAB_CONTROL_ENDPOINT,
          role: process.env.HISAAB_ARCHIVE_CONTROL_ROLE ?? "archive",
          token: process.env.HISAAB_ARCHIVE_CONTROL_TOKEN,
          recoveryId: process.env.HISAAB_RECOVERY_ID,
          registryId: process.env.HISAAB_CONTROL_REGISTRY_ID,
          signal,
        }),
        key: process.env.HISAAB_SERVICE_BACKUP_KEY,
        recoveryId: process.env.HISAAB_RECOVERY_ID,
      });
    }
    if (driver !== "s3") throw Error("Unsupported archive driver");
  }
  return new S3ArchiveStore({
    bucket: process.env[`HISAAB_${purpose}_BUCKET`],
    endpoint: process.env[`HISAAB_${purpose}_ENDPOINT`] || undefined,
    region: process.env[`HISAAB_${purpose}_REGION`],
    accessKeyId: process.env[`HISAAB_${purpose}_ACCESS_KEY_ID`],
    secretAccessKey: process.env[`HISAAB_${purpose}_SECRET_ACCESS_KEY`],
    signal,
  });
}

export function endDatabaseOnAbort(db, signal) {
  const stop = () => { void db.end().catch(() => {}); };
  if (signal.aborted) stop();
  else signal.addEventListener("abort", stop, { once: true });
  return () => signal.removeEventListener("abort", stop);
}

// Finish requests that were durably journaled before a database outage or a
// lost response. The periodic worker makes completion independent of a device.
export async function reconcileDeletions(db, source) {
  if (checkpointAge(source) > 3600000) throw Error("Stale journal export");
  await db.query("BEGIN");
  try {
    for (const record of source.revocations) {
      await db.query("SELECT public.hisaab_finalize_account_deletion($1,$2)", [
        record.owner_id,
        record.revoked_at,
      ]);
    }
    await db.query("COMMIT");
  } catch (error) {
    await db.query("ROLLBACK");
    throw error;
  }
}

export function recoveryInspection(result, snapshot, incidentAt) {
  if (!incidentAt) return result;
  const age = recoveryPointAge(snapshot, { incidentAt });
  if (age > recoveryPolicy.maximumAgeMs) {
    throw Error("Checkpoint misses incident RPO.");
  }
  return {
    ...result,
    liveCheckpointStatus: result.status,
    status: "recovery-ready",
    incidentAt,
    recoveryPointAgeSeconds: Math.floor(age / 1000),
  };
}

export async function execute(
  command,
  { output, signal, storeFactory = storeFromEnvironment } = {},
) {
  const operationSignal = AbortSignal.any([
    signal ?? new AbortController().signal,
    AbortSignal.timeout(120000),
  ]);
  const store = storeFactory(
    operationSignal,
    ["download-revocations", "initialize-journal"].includes(command)
      ? "JOURNAL"
      : "ARCHIVE",
  );
  const options = {
    store,
    key: process.env.HISAAB_SERVICE_BACKUP_KEY,
    recoveryId: process.env.HISAAB_RECOVERY_ID,
  };
  let db, detachDatabaseAbort;
  try {
    if (["download-revocations", "initialize-journal"].includes(command)) {
      const journal = new RevocationJournal({
        store,
        key: process.env.HISAAB_REVOCATION_KEY,
        recoveryId: options.recoveryId,
      });
      if (command === "initialize-journal") {
        await journal.initialize();
        return { status: "healthy", event: "journal-initialized" };
      }
      if (!output) throw Error("Private output required");
      const snapshot = await journal.export();
      await fs.writeFile(output, seal(snapshot, options.key), {
        flag: "wx",
        mode: 0o600,
      });
      return {
        status: "healthy",
        checkpoint: snapshot.createdAt,
        revocations: snapshot.revocations.length,
      };
    }
    if (["health", "verify", "download", "allocate-epoch"].includes(command)) {
      const { snapshot, ...observed } = await inspectArchive({
        ...options,
        full: command !== "health",
      });
      // Incident configuration never makes the live health monitor green.
      const result = command === "health" ? observed : recoveryInspection(
        observed,
        snapshot,
        process.env.HISAAB_INCIDENT_AT,
      );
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
    const connectionString = archiveDatabaseConnectionString(process.env);
    if (
      !["backup", "refresh"].includes(command) ||
      !connectionString
    ) {
      throw Error("Invalid recovery command.");
    }
    db = new pg.Client({
      ...databaseConnectionOptions(connectionString),
      connectionTimeoutMillis: 15000,
      statement_timeout: 30000,
      query_timeout: 35000,
      application_name: "hisaab-recovery",
    });
    detachDatabaseAbort = endDatabaseOnAbort(db, operationSignal);
    operationSignal.throwIfAborted();
    await db.connect();
    const journalStore = storeFactory(operationSignal, "JOURNAL");
    try {
      const source = await new RevocationJournal({
        store: journalStore,
        key: process.env.HISAAB_REVOCATION_KEY,
        recoveryId: options.recoveryId,
      }).export();
      await reconcileDeletions(db, source);
    } finally {
      journalStore.close();
    }
    const result = await runBackup({
      ...options,
      db,
      forceRefresh: command === "refresh",
    });
    if (process.env.HISAAB_ARCHIVE_DRIVER === "b2-d1") {
      await publishRecoveryHealth({ ...options,
        registryId: process.env.HISAAB_CONTROL_REGISTRY_ID, observed: result });
    }
    return result;
  } finally {
    detachDatabaseAbort?.();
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
      if (!["healthy", "recovery-ready"].includes(result.status)) {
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
