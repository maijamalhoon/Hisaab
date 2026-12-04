import { randomUUID } from "node:crypto";
import { maxArchiveBytes, open, seal } from "./service_backup.mjs";
import {
  archiveLocation,
  fail,
  hash,
  objectTime,
  recoveryPolicy,
  timestamp,
} from "./recovery_format.mjs";

const uuid = /^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$/;
const decimal = /^(0|[1-9][0-9]*)$/;
const markerKeys = ["owner_id", "cursor", "restore_epoch", "receipt_count"];
export const recoveryMetadataSql =
  `SELECT s.owner_id,s.cursor::text,s.restore_epoch,
  (SELECT count(*)::text FROM hisaab.sync_receipts r WHERE r.owner_id=s.owner_id) AS receipt_count
  FROM hisaab.sync_spaces s ORDER BY s.owner_id`;
export function validateMarker(marker) {
  if (
    !uuid.test(marker?.owner_id ?? "") ||
    !decimal.test(marker.cursor ?? "") || typeof marker.cursor !== "string" ||
    !decimal.test(marker.receipt_count ?? "") ||
    typeof marker.receipt_count !== "string" ||
    !Number.isInteger(marker.restore_epoch) || marker.restore_epoch < 1 ||
    marker.restore_epoch > 2147483647
  ) fail();
  if (
    marker.cursor.length > 19 || marker.receipt_count.length > 19 ||
    BigInt(marker.cursor) > 9223372036854775807n ||
    BigInt(marker.receipt_count) > 9223372036854775807n
  ) fail();
  return marker;
}
const sameMarker = (a, b) => markerKeys.every((field) => a[field] === b[field]);
export function needsOwnerCapture(marker, previous, at) {
  validateMarker(marker);
  if (!previous) return true;
  const old = validateMarker(previous.marker);
  if (
    old.owner_id !== marker.owner_id ||
    marker.restore_epoch < old.restore_epoch ||
    (marker.restore_epoch === old.restore_epoch &&
      (BigInt(marker.cursor) < BigInt(old.cursor) ||
        BigInt(marker.receipt_count) < BigInt(old.receipt_count)))
  ) {
    throw Error(
      "Database history moved backwards; allocate a fresh restore epoch.",
    );
  }
  return !sameMarker(marker, old) ||
    timestamp(previous.capturedAt, at) <= at - recoveryPolicy.ownerRefreshMs;
}

// No financial payload crosses the database connection for unchanged owners.
// Count includes receipt-only review results which do not advance state cursor.
export async function captureChanged(
  db,
  previous,
  now = Date.now(),
  { forceRefresh = false } = {},
) {
  const prior = new Map(
    (previous?.owners ?? []).map((owner) => [owner.marker.owner_id, owner]),
  );
  await db.query("BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY");
  try {
    const createdAt = new Date(now).toISOString();
    const markers = (await db.query(recoveryMetadataSql)).rows;
    const changed = markers.filter((marker) =>
      needsOwnerCapture(marker, prior.get(marker.owner_id), now) || forceRefresh
    ).map((m) => m.owner_id);
    const spaces = changed.length
      ? (await db.query(
        "SELECT owner_id,state,cursor,restore_epoch,updated_at FROM hisaab.sync_spaces WHERE owner_id=ANY($1::uuid[]) ORDER BY owner_id",
        [changed],
      )).rows
      : [];
    const receipts = changed.length
      ? (await db.query(
        "SELECT * FROM hisaab.sync_receipts WHERE owner_id=ANY($1::uuid[]) ORDER BY owner_id,op_id",
        [changed],
      )).rows
      : [];
    const revocations = (await db.query(
      "SELECT * FROM hisaab.deletion_register ORDER BY owner_id",
    )).rows;
    await db.query("COMMIT");
    return {
      format: "hisaab-recovery-delta",
      version: 1,
      createdAt,
      markers,
      spaces,
      receipts,
      revocations,
    };
  } catch (error) {
    await db.query("ROLLBACK");
    throw error;
  }
}

export function validateManifest(manifest, recoveryId, now) {
  if (
    manifest?.format !== "hisaab-recovery-manifest" || manifest.version !== 1 ||
    manifest.recoveryId !== recoveryId || !Array.isArray(manifest.owners) ||
    !Array.isArray(manifest.revocations)
  ) fail();
  const checkpoint = timestamp(manifest.createdAt, now), seen = new Set();
  let rawBytes = Buffer.byteLength(JSON.stringify(manifest.revocations));
  if (rawBytes > maxArchiveBytes) fail();
  for (const ref of manifest.owners) {
    const marker = validateMarker(ref.marker);
    if (seen.has(marker.owner_id)) fail();
    seen.add(marker.owner_id);
    const capturedAt = timestamp(ref.capturedAt, now);
    if (
      capturedAt > checkpoint ||
      objectTime(ref.objectKey, archiveLocation(recoveryId).owners) !==
        capturedAt ||
      timestamp(ref.expiresAt, now, true) !==
        capturedAt + recoveryPolicy.retentionMs ||
      !/^[a-f0-9]{64}$/.test(ref.sha256 ?? "") ||
      typeof ref.etag !== "string" || !ref.etag ||
      !Number.isSafeInteger(ref.bytes) || ref.bytes < 1 ||
      ref.bytes > maxArchiveBytes ||
      !Number.isSafeInteger(ref.rawBytes) || ref.rawBytes < 1 ||
      ref.rawBytes > maxArchiveBytes
    ) fail();
    rawBytes += ref.rawBytes;
    if (rawBytes > maxArchiveBytes) fail();
  }
  return manifest;
}
function validateOwner(value, ref, recoveryId, now) {
  if (
    value?.format !== "hisaab-recovery-owner" || value.version !== 1 ||
    value.recoveryId !== recoveryId || value.capturedAt !== ref.capturedAt ||
    value.expiresAt !== ref.expiresAt ||
    timestamp(ref.expiresAt, now, true) <= now ||
    !sameMarker(validateMarker(value.marker), ref.marker) ||
    value.space?.owner_id !== ref.marker.owner_id ||
    String(value.space.cursor) !== ref.marker.cursor ||
    value.space.restore_epoch !== ref.marker.restore_epoch ||
    !Array.isArray(value.receipts) ||
    String(value.receipts.length) !== ref.marker.receipt_count
  ) fail();
  const seen = new Set();
  for (const receipt of value.receipts) {
    if (
      receipt.owner_id !== ref.marker.owner_id ||
      typeof receipt.op_id !== "string" || seen.has(receipt.op_id)
    ) fail();
    seen.add(receipt.op_id);
  }
  if (Buffer.byteLength(JSON.stringify(value)) !== ref.rawBytes) fail();
  return value;
}
export async function loadOwner({ store, key, recoveryId, ref, now }) {
  const object = await store.get(ref.objectKey);
  if (
    !object || object.bytes.length !== ref.bytes ||
    hash(object.bytes) !== ref.sha256
  ) fail();
  return validateOwner(open(object.bytes, key), ref, recoveryId, now);
}
export async function hydrateManifest(
  { store, key, recoveryId, manifest, now },
) {
  validateManifest(manifest, recoveryId, now);
  const spaces = [], receipts = [];
  for (const ref of manifest.owners) {
    const value = await loadOwner({ store, key, recoveryId, ref, now });
    spaces.push(value.space);
    for (const receipt of value.receipts) receipts.push(receipt);
  }
  return {
    format: "hisaab-service-snapshot",
    version: 1,
    createdAt: manifest.createdAt,
    spaces,
    receipts,
    revocations: manifest.revocations,
  };
}
export async function storeOwner(
  { store, key, recoveryId, marker, space, receipts, createdAt, now },
) {
  const expiresAt = new Date(Date.parse(createdAt) + recoveryPolicy.retentionMs)
    .toISOString();
  const value = {
    format: "hisaab-recovery-owner",
    version: 1,
    recoveryId,
    capturedAt: createdAt,
    expiresAt,
    marker,
    space,
    receipts,
  };
  const bytes = seal(value, key);
  const objectKey = `${archiveLocation(recoveryId).owners}${
    Date.parse(createdAt)
  }-${randomUUID()}.hisaab-service`;
  const ref = {
    marker,
    capturedAt: createdAt,
    expiresAt,
    objectKey,
    sha256: hash(bytes),
    bytes: bytes.length,
    rawBytes: Buffer.byteLength(JSON.stringify(value)),
    etag: "pending",
  };
  validateOwner(value, ref, recoveryId, now);
  await store.put(objectKey, bytes, { absent: true });
  const remote = await store.get(objectKey);
  if (
    !remote?.etag || remote.bytes.length !== ref.bytes ||
    hash(remote.bytes) !== ref.sha256
  ) fail();
  ref.etag = remote.etag;
  validateOwner(open(remote.bytes, key), ref, recoveryId, now);
  return ref;
}
export async function verifyOwnerReference({ store, ref, now }) {
  if (timestamp(ref.expiresAt, now, true) <= now) fail();
  const meta = await store.head(ref.objectKey);
  if (!meta || meta.etag !== ref.etag || meta.bytes !== ref.bytes) fail();
}
