import { createHash, createHmac, pbkdf2Sync, randomBytes } from "node:crypto";
import {
  checkpointProject,
  databaseInventory,
  wireCheckpointVersions,
} from "./database_checkpoint.mjs";
import {
  verifyArchiveWorkerAccess,
  verifyCanonicalDatabase,
  verifyDeviceMigrationAccess,
  verifyWireAccess,
} from "./database_rollout.mjs";

const invalid = () => {
  throw Error("Archive database setup unavailable.");
};
export function verifyPersistedArchiveCandidate(
  candidate,
  password,
  expiresAt,
) {
  if (
    candidate?.format !== "hisaab-archive-database-dpapi-v1" ||
    candidate.projectId !== checkpointProject ||
    candidate.expiresAt !== expiresAt ||
    !/^[a-f0-9]{64}$/.test(password ?? "") ||
    candidate.passwordSha256 !==
      createHash("sha256").update(password).digest("hex") ||
    typeof candidate.passwordDpapi !== "string" ||
    candidate.passwordDpapi.length < 64
  ) invalid();
}
export function archivePasswordVerifier(password) {
  if (!/^[a-f0-9]{64}$/.test(password ?? "")) invalid();
  const salt = randomBytes(16), iterations = 16384;
  const salted = pbkdf2Sync(password, salt, iterations, 32, "sha256");
  try {
    const client = createHmac("sha256", salted).update("Client Key").digest();
    const stored = createHash("sha256").update(client).digest("base64");
    client.fill(0);
    const server = createHmac("sha256", salted).update("Server Key").digest(
      "base64",
    );
    return `SCRAM-SHA-256$${iterations}:${
      salt.toString("base64")
    }$${stored}:${server}`;
  } finally {
    salted.fill(0);
  }
}

export async function provisionArchiveWorker(
  db,
  { password, expiresAt, checkpoint, verifyLogin, now = Date.now() },
) {
  const expires = Date.parse(expiresAt);
  if (
    !/^[a-f0-9]{64}$/.test(password ?? "") || !Number.isSafeInteger(now) ||
    !Number.isFinite(expires) ||
    new Date(expires).toISOString() !== expiresAt ||
    expires <= now || expires > now + 90 * 86400000 ||
    checkpoint?.projectId !== checkpointProject ||
    !Number.isFinite(Date.parse(checkpoint.capturedAt)) ||
    now - Date.parse(checkpoint.capturedAt) > 3600000 ||
    Date.parse(checkpoint.capturedAt) > now + 60000 ||
    JSON.stringify(checkpoint.inventory?.migrations?.map((r) => r.version)) !==
      JSON.stringify(wireCheckpointVersions) ||
    !/^[a-f0-9]{64}$/.test(checkpoint.inventory.triggersSha256 ?? "") ||
    typeof verifyLogin !== "function"
  ) invalid();
  let resumed = false;
  await db.query("BEGIN");
  try {
    await db.query(
      "SET LOCAL lock_timeout='5s'; SET LOCAL statement_timeout='20s'",
    );
    if (
      !(await db.query(
        "SELECT pg_try_advisory_xact_lock(1212764977,20261203) AS locked",
      )).rows[0].locked
    ) invalid();
    if (
      JSON.stringify(await databaseInventory(db, { includeTriggers: true })) !==
        JSON.stringify(checkpoint.inventory)
    ) invalid();
    await verifyCanonicalDatabase(db);
    await verifyDeviceMigrationAccess(db);
    await verifyWireAccess(db);
    const role = (await db.query(
      "SELECT rolcanlogin,rolvaliduntil FROM pg_roles WHERE rolname='hisaab_archive_worker'",
    )).rows[0];
    if (!role) invalid();
    resumed = role.rolcanlogin;
    await verifyArchiveWorkerAccess(db, { loginEnabled: resumed, now });
    if (resumed) {
      if (
        !(role.rolvaliduntil instanceof Date) ||
        role.rolvaliduntil.getTime() !== expires
      ) invalid();
    } else {
      // The plaintext password never enters SQL text or provider query logs.
      // Both interpolations are internally generated and strictly validated.
      const verifier = archivePasswordVerifier(password);
      await db.query(
        `ALTER ROLE hisaab_archive_worker LOGIN PASSWORD '${verifier}' VALID UNTIL '${expiresAt}'`,
      );
      await verifyArchiveWorkerAccess(db, { loginEnabled: true, now });
    }
    await db.query("COMMIT");
  } catch (error) {
    await db.query("ROLLBACK").catch(() => {});
    throw error;
  }
  // A lost commit acknowledgement leaves the persisted candidate intact. A
  // retry proves its login; it never rotates an already-enabled credential.
  await verifyLogin();
  return {
    status: "verified-archive-database-login",
    projectId: checkpointProject,
    checkedAt: new Date().toISOString(),
    expiresAt,
    resumed,
    noBypassRls: true,
    noAuthReads: true,
    noFinancialWrites: true,
    connectionLimit: 2,
    runtimeUploaded: false,
    scheduleActivated: false,
  };
}

export async function verifyArchiveLogin(db) {
  const who =
    (await db.query("SELECT current_user AS role,session_user AS login"))
      .rows[0];
  if (who.role !== "hisaab_archive_worker" || who.login !== who.role) invalid();
  for (const table of ["sync_spaces", "sync_receipts", "deletion_register"]) {
    await db.query(`SELECT count(*)::text FROM hisaab.${table}`);
  }
  // Real denied queries, not just an inventory claim. Each failing financial
  // write is enclosed in a transaction and rolled back even if a grant drifted.
  for (
    const query of [
      "SELECT * FROM auth.users LIMIT 0",
      "SELECT * FROM auth.sessions LIMIT 0",
      "UPDATE hisaab.sync_spaces SET cursor=cursor WHERE false",
    ]
  ) {
    await db.query("BEGIN");
    let denied = false;
    try {
      await db.query(query);
    } catch (error) {
      denied = error.code === "42501";
    } finally {
      await db.query("ROLLBACK");
    }
    if (!denied) invalid();
  }
}
