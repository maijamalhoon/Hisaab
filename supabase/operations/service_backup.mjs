import { createCipheriv, createDecipheriv, randomBytes } from "node:crypto";
import fs from "node:fs/promises";
import { gunzipSync, gzipSync } from "node:zlib";
import pg from "pg";
import { fileURLToPath } from "node:url";
import path from "node:path";
const { Client } = pg;
const magic = Buffer.from("HISAAB-SERVICE-v2\n");
const legacyMagic = Buffer.from("HISAAB-SERVICE-v1\n");
export const maxArchiveBytes = 512 * 1024 * 1024;
const keyBytes = (key) => {
  if (!/^[a-fA-F0-9]{64}$/.test(key ?? "")) {
    throw Error("A separate 256-bit backup key is required.");
  }
  return Buffer.from(key, "hex");
};
export function seal(value, key) {
  const nonce = randomBytes(12),
    cipher = createCipheriv("aes-256-gcm", keyBytes(key), nonce);
  cipher.setAAD(magic);
  const raw = Buffer.from(JSON.stringify(value), "utf8");
  if (raw.length > maxArchiveBytes) {
    throw Error("Snapshot exceeds archive limit.");
  }
  const encrypted = Buffer.concat([
    cipher.update(gzipSync(raw)),
    cipher.final(),
  ]);
  const archive = Buffer.concat([magic, nonce, cipher.getAuthTag(), encrypted]);
  if (archive.length > maxArchiveBytes) throw Error("Archive exceeds limit.");
  return archive;
}
export function open(bytes, key) {
  const header = bytes.subarray(0, magic.length);
  if (
    bytes.length < magic.length + 28 || bytes.length > maxArchiveBytes ||
    (!header.equals(magic) && !header.equals(legacyMagic))
  ) throw Error("Unsupported backup.");
  const decipher = createDecipheriv(
    "aes-256-gcm",
    keyBytes(key),
    bytes.subarray(magic.length, magic.length + 12),
  );
  decipher.setAAD(header);
  decipher.setAuthTag(bytes.subarray(magic.length + 12, magic.length + 28));
  const plain = Buffer.concat([
    decipher.update(bytes.subarray(magic.length + 28)),
    decipher.final(),
  ]);
  return JSON.parse(
    (header.equals(magic)
      ? gunzipSync(plain, { maxOutputLength: maxArchiveBytes })
      : plain).toString("utf8"),
  );
}
export async function capture(db) {
  await db.query("BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY");
  try {
    const rows = async (table) =>
      (await db.query(
        `SELECT ${
          table === "sync_spaces"
            ? "owner_id,state,cursor,restore_epoch,updated_at"
            : "*"
        } FROM hisaab.${table}`,
      )).rows;
    const result = {
      format: "hisaab-service-snapshot",
      version: 1,
      createdAt: new Date().toISOString(),
      spaces: await rows("sync_spaces"),
      receipts: await rows("sync_receipts"),
      revocations: await rows("deletion_register"),
    };
    await db.query("COMMIT");
    return result;
  } catch (e) {
    await db.query("ROLLBACK");
    throw e;
  }
}
export function checkpointAge(snapshot, now = Date.now()) {
  if (
    snapshot?.format !== "hisaab-service-snapshot" || snapshot.version !== 1 ||
    !Array.isArray(snapshot.spaces) || !Array.isArray(snapshot.receipts) ||
    !Array.isArray(snapshot.revocations)
  ) {
    throw Error("Unsupported service snapshot.");
  }
  const age = now - Date.parse(snapshot.createdAt);
  if (!Number.isFinite(age) || age < -60000) {
    throw Error("Invalid checkpoint time.");
  }
  return Math.max(0, age);
}

// RPO measures data at risk at the incident, not time spent restoring service.
// The current clock still validates that the checkpoint/incident are plausible.
export function recoveryPointAge(
  snapshot,
  { incidentAt, now = Date.now() } = {},
) {
  const age = checkpointAge(snapshot, now);
  if (incidentAt == null) return age;
  if (
    typeof incidentAt !== "string" ||
    !/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d{1,3})?Z$/.test(incidentAt)
  ) {
    throw Error("Supply the verified incident time in UTC.");
  }
  const instant = Date.parse(incidentAt);
  if (
    !Number.isFinite(instant) || instant > now + 60000 ||
    new Date(instant).toISOString().slice(0, 19) !== incidentAt.slice(0, 19)
  ) {
    throw Error("Invalid incident time.");
  }
  return checkpointAge(snapshot, instant);
}
export async function restore(
  db,
  snapshot,
  { currentRevocations, allowStale = false, restoreEpoch, incidentAt } = {},
) {
  if (!Array.isArray(currentRevocations)) {
    throw Error("Supply current independent revocations before restoring.");
  }
  const age = recoveryPointAge(snapshot, { incidentAt });
  if (
    !Number.isInteger(restoreEpoch) || restoreEpoch < 2 ||
    restoreEpoch > 2147483647 ||
    snapshot.spaces.some((r) =>
      !Number.isInteger(r.restore_epoch) || r.restore_epoch < 1 ||
      r.restore_epoch >= restoreEpoch
    )
  ) {
    throw Error("Allocate a fresh independent restore epoch before restoring.");
  }
  if (!allowStale && age > 3600000) {
    throw Error(
      "This checkpoint exceeds the one-hour RPO target. Review before using allowStale.",
    );
  }
  const revoked = new Set(
    [...snapshot.revocations, ...currentRevocations].map((r) => r.owner_id),
  );
  await db.query("BEGIN");
  try {
    if (
      (await db.query(
        "SELECT (SELECT count(*) FROM hisaab.sync_spaces) + (SELECT count(*) FROM hisaab.sync_receipts) AS n",
      )).rows[0]
        .n !== "0"
    ) throw Error("Restore requires an empty target.");
    // Identity UUIDs must already be restored by the identity provider. Never
    // recreate sessions or silently assign old money to a new identity.
    for (const r of snapshot.spaces) {
      if (revoked.has(r.owner_id)) continue;
      if (
        !(await db.query("SELECT id FROM auth.users WHERE id=$1", [r.owner_id]))
          .rowCount
      ) {
        throw Error(
          "Restore verified identity mappings before financial data.",
        );
      }
      await db.query(
        "INSERT INTO hisaab.sync_spaces(owner_id,state,cursor,restore_epoch,updated_at) VALUES($1,$2,$3,$4,$5)",
        [
          r.owner_id,
          r.state,
          r.cursor,
          restoreEpoch,
          r.updated_at,
        ],
      );
    }
    for (const r of snapshot.receipts) {
      if (revoked.has(r.owner_id)) continue;
      await db.query(
        "INSERT INTO hisaab.sync_receipts(owner_id,op_id,payload_hash,result,created_at) VALUES($1,$2,$3,$4,$5)",
        [r.owner_id, r.op_id, r.payload_hash, r.result, r.created_at],
      );
    }
    for (const r of [...snapshot.revocations, ...currentRevocations]) {
      await db.query(
        `INSERT INTO hisaab.deletion_register(owner_id,revoked_at,purge_due_at,purged_at) VALUES($1,$2,$3,$4)
        ON CONFLICT(owner_id) DO UPDATE SET revoked_at=least(deletion_register.revoked_at,excluded.revoked_at),purge_due_at=least(deletion_register.purge_due_at,excluded.purge_due_at)`,
        [r.owner_id, r.revoked_at, r.purge_due_at, r.purged_at],
      );
      await db.query("DELETE FROM auth.sessions WHERE user_id=$1", [
        r.owner_id,
      ]);
    }
    // Restored access always starts with fresh authentication.
    await db.query(
      "DELETE FROM auth.sessions WHERE user_id IN(SELECT owner_id FROM hisaab.sync_spaces)",
    );
    await db.query("COMMIT");
    return {
      restoredUsers: snapshot.spaces.filter((r) =>
        !revoked.has(r.owner_id)
      ).length,
      checkpoint: snapshot.createdAt,
      restoreEpoch,
      requiresFreshSignIn: true,
    };
  } catch (e) {
    await db.query("ROLLBACK");
    throw e;
  }
}

if (
  process.argv[1] &&
  path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)
) {
  const [command, file, revocationsFile] = process.argv.slice(2),
    key = process.env.HISAAB_SERVICE_BACKUP_KEY;
  let db;
  try {
    if (command === "check") {
      const snapshot = open(await fs.readFile(file), key),
        age = recoveryPointAge(snapshot, {
          incidentAt: process.env.HISAAB_INCIDENT_AT || undefined,
        });
      console.log(
        JSON.stringify({
          checkpoint: snapshot.createdAt,
          checkpointAgeSecondsNow: Math.round(checkpointAge(snapshot) / 1000),
          recoveryPointAgeSeconds: Math.round(age / 1000),
          incidentAt: process.env.HISAAB_INCIDENT_AT ?? null,
          withinOneHour: age <= 3600000,
        }),
      );
      if (age > 3600000) process.exitCode = 1;
    } else {
      if (!process.env.HISAAB_OPERATIONS_DB_URL) {
        throw Error("Set the protected operations database connection.");
      }
      db = new Client({
        connectionString: process.env.HISAAB_OPERATIONS_DB_URL,
        ssl: { rejectUnauthorized: true },
      });
      await db.connect();
      if (command === "backup") {
        const snapshot = await capture(db);
        await fs.writeFile(file, seal(snapshot, key), {
          mode: 0o600,
          flag: "wx",
        });
        console.log(
          JSON.stringify({
            checkpoint: snapshot.createdAt,
            users: snapshot.spaces.length,
          }),
        );
      } else if (command === "restore") {
        if (!revocationsFile) {
          throw Error(
            "Supply the latest independently retained encrypted revocation file.",
          );
        }
        const snapshot = open(await fs.readFile(file), key),
          revocations = open(await fs.readFile(revocationsFile), key);
        if (checkpointAge(revocations) > 3600000) {
          throw Error("Stale revocation source.");
        }
        console.log(
          JSON.stringify(
            await restore(db, snapshot, {
              currentRevocations: revocations.revocations,
              restoreEpoch: Number(process.env.HISAAB_RESTORE_EPOCH),
              incidentAt: process.env.HISAAB_INCIDENT_AT || undefined,
            }),
          ),
        );
      } else throw Error("Use backup, check, or restore.");
    }
  } catch (_) {
    console.error(
      "Operation failed. Check credentials, backup authentication, checkpoint age, revocation source and empty-target requirements. No secret values were logged.",
    );
    process.exitCode = 1;
  } finally {
    await db?.end();
  }
}
