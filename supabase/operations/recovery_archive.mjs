import { createHash, randomUUID } from "node:crypto";
import { capture, checkpointAge, open, seal } from "./service_backup.mjs";

const day = 86400000;
export const recoveryPolicy = Object.freeze({
  intervalMs: 15 * 60000,
  warningAgeMs: 45 * 60000,
  maximumAgeMs: 60 * 60000,
  retentionMs: 29 * day,
});
const hash = (bytes) => createHash("sha256").update(bytes).digest("hex");
const fail = () => {
  throw Error("Recovery archive validation failed.");
};
const timestamp = (value, now, allowFuture = false) => {
  const time = typeof value === "string" ? Date.parse(value) : NaN;
  if (!Number.isFinite(time) || (!allowFuture && time > now + 60000)) fail();
  return time;
};

export function archiveLocation(recoveryId) {
  if (!/^[a-z0-9][a-z0-9-]{2,62}$/.test(recoveryId ?? "")) fail();
  const prefix = `hisaab/${recoveryId}/`;
  return {
    prefix,
    snapshots: `${prefix}snapshots/`,
    head: `${prefix}latest.hisaab-service`,
  };
}

function validateHead(value, recoveryId, now) {
  const location = archiveLocation(recoveryId);
  if (
    value?.format !== "hisaab-recovery-head" || value.version !== 1 ||
    value.recoveryId !== recoveryId ||
    !/^[a-f0-9]{64}$/.test(value.sha256 ?? "") ||
    !value.objectKey?.startsWith(location.snapshots) ||
    !/^\d{13}-[a-f0-9-]{36}\.hisaab-service$/.test(
      value.objectKey.slice(location.snapshots.length),
    )
  ) fail();
  const checkpoint = timestamp(value.checkpoint, now);
  if (
    Number(
        value.objectKey.slice(
          location.snapshots.length,
          location.snapshots.length + 13,
        ),
      ) !== checkpoint ||
    timestamp(value.verifiedAt, now) < checkpoint ||
    timestamp(value.retentionVerifiedAt, now) < checkpoint ||
    timestamp(value.expiresAt, now, true) !==
      checkpoint + recoveryPolicy.retentionMs
  ) fail();
  return value;
}

async function currentHead(store, key, recoveryId, now) {
  const location = archiveLocation(recoveryId);
  const existing = await store.get(location.head);
  return existing == null ? null : {
    etag: existing.etag,
    value: validateHead(open(existing.bytes, key), recoveryId, now),
  };
}

export async function inspectArchive(
  { store, key, recoveryId, now = Date.now(), full = false },
) {
  await store.assertUnversioned();
  const head = await currentHead(store, key, recoveryId, now);
  if (!head) throw Error("No verified recovery checkpoint.");
  const value = head.value;
  const ageMs = Math.max(0, now - timestamp(value.checkpoint, now));
  const retentionAge = Math.max(
    0,
    now - timestamp(value.retentionVerifiedAt, now),
  );
  const status = ageMs > recoveryPolicy.maximumAgeMs ||
      retentionAge > recoveryPolicy.maximumAgeMs
    ? "overdue"
    : ageMs >= recoveryPolicy.warningAgeMs ||
        retentionAge >= recoveryPolicy.warningAgeMs
    ? "warning"
    : "healthy";
  let snapshot;
  if (full) {
    const object = await store.get(value.objectKey);
    if (!object || hash(object.bytes) !== value.sha256) fail();
    const envelope = open(object.bytes, key);
    if (
      envelope?.format !== "hisaab-recovery-archive" ||
      envelope.version !== 1 ||
      envelope.recoveryId !== recoveryId ||
      envelope.expiresAt !== value.expiresAt ||
      envelope.snapshot?.createdAt !== value.checkpoint ||
      timestamp(value.expiresAt, now, true) <= now
    ) fail();
    checkpointAge(envelope.snapshot, now);
    snapshot = envelope.snapshot;
  }
  return {
    status,
    checkpoint: value.checkpoint,
    ageSeconds: Math.floor(ageMs / 1000),
    verifiedAt: value.verifiedAt,
    expiresAt: value.expiresAt,
    objectKey: value.objectKey,
    ...(full ? { snapshot } : {}),
  };
}

// Use a dedicated unversioned private bucket. A delete marker is not erasure.
export async function pruneArchives({ store, recoveryId, now = Date.now() }) {
  const { snapshots } = archiveLocation(recoveryId);
  let removed = 0;
  for await (const object of store.list(snapshots)) {
    const match = /^(\d{13})-[a-f0-9-]{36}\.hisaab-service$/.exec(
      object.key.slice(snapshots.length),
    );
    if (!object.key.startsWith(snapshots) || !match) fail();
    if (Number(match[1]) + recoveryPolicy.retentionMs > now) continue;
    await store.remove(object.key);
    if (await store.get(object.key)) {
      throw Error("Archive deletion not verified.");
    }
    removed++;
  }
  return removed;
}

export async function publishArchive(
  { store, key, recoveryId, snapshot, clock = Date.now },
) {
  const startedAt = clock();
  const location = archiveLocation(recoveryId);
  await store.assertUnversioned();
  if (checkpointAge(snapshot, startedAt) >= recoveryPolicy.warningAgeMs) {
    throw Error("Capture is too old to publish as healthy.");
  }
  const prior = await currentHead(store, key, recoveryId, startedAt);
  if (
    prior &&
    Date.parse(prior.value.checkpoint) >= Date.parse(snapshot.createdAt)
  ) {
    throw Error("A newer checkpoint is already published.");
  }
  const expiresAt = new Date(
    Date.parse(snapshot.createdAt) + recoveryPolicy.retentionMs,
  ).toISOString();
  const objectKey = `${location.snapshots}${
    Date.parse(snapshot.createdAt)
  }-${randomUUID()}.hisaab-service`;
  const bytes = seal({
    format: "hisaab-recovery-archive",
    version: 1,
    recoveryId,
    expiresAt,
    snapshot,
  }, key);
  await store.put(objectKey, bytes, { absent: true });
  const remote = await store.get(objectKey);
  if (
    !remote || hash(remote.bytes) !== hash(bytes) ||
    JSON.stringify(open(remote.bytes, key).snapshot) !==
      JSON.stringify(snapshot)
  ) fail();
  const removed = await pruneArchives({ store, recoveryId, now: clock() });
  if (checkpointAge(snapshot, clock()) >= recoveryPolicy.warningAgeMs) {
    throw Error("Upload missed the freshness margin.");
  }
  const verifiedAt = new Date(clock()).toISOString();
  const head = {
    format: "hisaab-recovery-head",
    version: 1,
    recoveryId,
    checkpoint: snapshot.createdAt,
    expiresAt,
    verifiedAt,
    retentionVerifiedAt: verifiedAt,
    objectKey,
    sha256: hash(bytes),
  };
  await store.put(
    location.head,
    seal(head, key),
    prior ? { etag: prior.etag } : { absent: true },
  );
  // The published marker is authenticated after a remote round trip too.
  const result = await inspectArchive({ store, key, recoveryId, now: clock() });
  if (Date.parse(result.checkpoint) < Date.parse(snapshot.createdAt)) fail();
  return { ...result, uploadedBytes: bytes.length, expiredRemoved: removed };
}

export async function runBackup({ db, ...options }) {
  return publishArchive({ ...options, snapshot: await capture(db) });
}

// This counter lives outside database snapshots. Failed restores burn a number;
// restoring the same checkpoint twice must never reuse the old device epoch.
export async function allocateRestoreEpoch(
  { store, key, recoveryId, snapshot },
) {
  checkpointAge(snapshot);
  await store.assertUnversioned();
  const registryKey = `${
    archiveLocation(recoveryId).prefix
  }restore-generation.hisaab-service`;
  const minimum = snapshot.spaces.reduce((maximum, row) => {
    if (
      !Number.isInteger(row.restore_epoch) || row.restore_epoch < 1 ||
      row.restore_epoch >= 2147483647
    ) fail();
    return Math.max(maximum, row.restore_epoch);
  }, 1);
  for (let attempt = 0; attempt < 5; attempt++) {
    const previous = await store.get(registryKey);
    let current = 1;
    if (previous) {
      const record = open(previous.bytes, key);
      if (
        record?.format !== "hisaab-restore-generation" ||
        record.version !== 1 || record.recoveryId !== recoveryId ||
        !Number.isInteger(record.epoch) || record.epoch < 2 ||
        record.epoch > 2147483647
      ) fail();
      current = record.epoch;
    }
    const epoch = Math.max(current, minimum) + 1;
    if (epoch > 2147483647) fail();
    const record = seal({
      format: "hisaab-restore-generation",
      version: 1,
      recoveryId,
      epoch,
    }, key);
    try {
      await store.put(
        registryKey,
        record,
        previous ? { etag: previous.etag } : { absent: true },
      );
    } catch (e) {
      if (
        e.name === "PreconditionFailed" || e.$metadata?.httpStatusCode === 412
      ) continue;
      throw e;
    }
    const verified = await store.get(registryKey);
    if (!verified || open(verified.bytes, key).epoch < epoch) fail();
    return epoch;
  }
  throw Error("Restore epoch allocation is busy.");
}
