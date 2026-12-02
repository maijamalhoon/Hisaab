import { createCipheriv, createDecipheriv, randomBytes } from "node:crypto";
import fs from "node:fs/promises";
import { createRequire } from "node:module";
import { fileURLToPath } from "node:url";
import path from "node:path";
const require = createRequire(
  new URL("../../experiments/backend/package.json", import.meta.url),
);
const { Client } = require("pg");
const magic = Buffer.from("HISAAB-SERVICE-v1\n");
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
  const encrypted = Buffer.concat([
    cipher.update(JSON.stringify(value), "utf8"),
    cipher.final(),
  ]);
  return Buffer.concat([magic, nonce, cipher.getAuthTag(), encrypted]);
}
export function open(bytes, key) {
  if (
    bytes.length > 512 * 1024 * 1024 ||
    !bytes.subarray(0, magic.length).equals(magic)
  ) throw Error("Unsupported backup.");
  const decipher = createDecipheriv(
    "aes-256-gcm",
    keyBytes(key),
    bytes.subarray(magic.length, magic.length + 12),
  );
  decipher.setAAD(magic);
  decipher.setAuthTag(bytes.subarray(magic.length + 12, magic.length + 28));
  return JSON.parse(
    Buffer.concat([
      decipher.update(bytes.subarray(magic.length + 28)),
      decipher.final(),
    ]).toString("utf8"),
  );
}
export async function capture(db) {
  await db.query("BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY");
  try {
    const rows = async (table) =>
      (await db.query(`SELECT * FROM hisaab.${table}`)).rows;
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
  if (snapshot.format !== "hisaab-service-snapshot" || snapshot.version !== 1) {
    throw Error("Unsupported service snapshot.");
  }
  const age = now - Date.parse(snapshot.createdAt);
  if (!Number.isFinite(age) || age < -60000) {
    throw Error("Invalid checkpoint time.");
  }
  return Math.max(0, age);
}
export async function restore(
  db,
  snapshot,
  { currentRevocations, allowStale = false } = {},
) {
  if (!Array.isArray(currentRevocations)) {
    throw Error("Supply current independent revocations before restoring.");
  }
  if (!allowStale && checkpointAge(snapshot) > 3600000) {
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
      (await db.query("SELECT count(*)::int n FROM hisaab.sync_spaces")).rows[0]
        .n !== 0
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
          Number(r.restore_epoch) + 1,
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
        age = checkpointAge(snapshot);
      console.log(
        JSON.stringify({
          checkpoint: snapshot.createdAt,
          ageSeconds: Math.round(age / 1000),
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
        console.log(
          JSON.stringify(
            await restore(db, snapshot, {
              currentRevocations: revocations.revocations,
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
