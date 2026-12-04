import { randomUUID } from "node:crypto";
import { assertArchiveStorage } from "./b2_d1_archive_store.mjs";
import { checkpointAge, open, seal } from "./service_backup.mjs";
import {
  archiveLocation,
  fail,
  hash,
  objectTime,
  recoveryPolicy,
  timestamp,
} from "./recovery_format.mjs";
import {
  captureChanged,
  hydrateManifest,
  needsOwnerCapture,
  storeOwner,
  validateManifest,
  verifyOwnerReference,
} from "./incremental_backup.mjs";
export { archiveLocation, recoveryPolicy } from "./recovery_format.mjs";

function validateHead(value, recoveryId, now) {
  const location = archiveLocation(recoveryId);
  if (
    value?.format !== "hisaab-recovery-head" ||
    ![1, 2].includes(value.version) ||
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

async function readEnvelope({ store, key, recoveryId, head, now }) {
  const object = await store.get(head.objectKey);
  if (!object || hash(object.bytes) !== head.sha256) fail();
  const value = open(object.bytes, key);
  if (
    value?.format !== "hisaab-recovery-archive" ||
    value.version !== head.version ||
    value.recoveryId !== recoveryId || value.expiresAt !== head.expiresAt ||
    timestamp(value.expiresAt, now, true) <= now
  ) fail();
  const capturedAt = value.version === 1
    ? value.snapshot?.createdAt
    : value.manifest?.createdAt;
  if (capturedAt !== head.checkpoint) fail();
  if (value.version === 2) validateManifest(value.manifest, recoveryId, now);
  return value;
}

export async function inspectArchive(
  { store, key, recoveryId, now = Date.now(), full = false },
) {
  await assertArchiveStorage(store);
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
    const envelope = await readEnvelope({
      store,
      key,
      recoveryId,
      head: value,
      now,
    });
    snapshot = envelope.version === 1
      ? envelope.snapshot
      : await hydrateManifest({
        store,
        key,
        recoveryId,
        manifest: envelope.manifest,
        now,
      });
    checkpointAge(snapshot, now);
  }
  return {
    status,
    checkpoint: value.checkpoint,
    ageSeconds: Math.floor(ageMs / 1000),
    verifiedAt: value.verifiedAt,
    retentionVerifiedAt: value.retentionVerifiedAt,
    headEtag: head.etag,
    expiresAt: value.expiresAt,
    objectKey: value.objectKey,
    ...(full ? { snapshot } : {}),
  };
}

// Dedicated private storage: unversioned S3 or explicit all-version B2 policy.
export async function pruneArchives({ store, recoveryId, now = Date.now() }) {
  const { snapshots, owners } = archiveLocation(recoveryId);
  let removed = 0;
  for (const prefix of [snapshots, owners]) {
    for await (const object of store.list(prefix)) {
      const capturedAt = objectTime(object.key, prefix);
      if (capturedAt + recoveryPolicy.retentionMs > now) continue;
      await store.remove(object.key);
      if (await store.head(object.key)) {
        throw Error("Archive deletion not verified.");
      }
      removed++;
    }
  }
  return removed;
}

export async function publishArchive(
  { store, key, recoveryId, snapshot, clock = Date.now },
) {
  const startedAt = clock();
  const location = archiveLocation(recoveryId);
  await assertArchiveStorage(store);
  if (checkpointAge(snapshot, startedAt) >= recoveryPolicy.warningAgeMs) {
    throw Error("Capture is too old to publish as healthy.");
  }
  const prior = await currentHead(store, key, recoveryId, startedAt);
  if (prior?.value.version === 2) {
    throw Error("Use segmented refresh after archive migration.");
  }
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

export async function publishIncremental(
  {
    store,
    key,
    recoveryId,
    captureChanges,
    clock = Date.now,
    forceRefresh = false,
  },
) {
  const start = clock();
  await assertArchiveStorage(store);
  const prior = await currentHead(store, key, recoveryId, start);
  let previous = null;
  if (prior) {
    const envelope = await readEnvelope({
      store,
      key,
      recoveryId,
      head: prior.value,
      now: start,
    });
    if (envelope.version === 2) previous = envelope.manifest;
    else {
      // First segmented publication must also detect a rollback relative to
      // the legacy full checkpoint. Its owners are all recaptured once.
      checkpointAge(envelope.snapshot, start);
      const counts = new Map();
      for (const receipt of envelope.snapshot.receipts) {
        counts.set(receipt.owner_id, (counts.get(receipt.owner_id) ?? 0) + 1);
      }
      previous = {
        owners: envelope.snapshot.spaces.map((space) => ({
          marker: {
            owner_id: space.owner_id,
            cursor: String(space.cursor),
            restore_epoch: space.restore_epoch,
            receipt_count: String(counts.get(space.owner_id) ?? 0),
          },
          capturedAt: new Date(start - recoveryPolicy.ownerRefreshMs)
            .toISOString(),
        })),
      };
    }
  }
  const delta = await captureChanges(previous, start);
  if (
    delta?.format !== "hisaab-recovery-delta" || delta.version !== 1 ||
    !Array.isArray(delta.markers) || !Array.isArray(delta.spaces) ||
    !Array.isArray(delta.receipts) || !Array.isArray(delta.revocations)
  ) fail();
  const capturedAt = timestamp(delta.createdAt, start);
  if (
    start - capturedAt >= recoveryPolicy.warningAgeMs ||
    (prior && Date.parse(prior.value.checkpoint) >= capturedAt)
  ) fail();
  const old = new Map(
    (previous?.owners ?? []).map((ref) => [ref.marker.owner_id, ref]),
  );
  const currentOwners = new Set(delta.markers.map((marker) => marker.owner_id));
  const revokedOwners = new Set(
    delta.revocations.map((record) => record.owner_id),
  );
  for (const ownerId of old.keys()) {
    if (!currentOwners.has(ownerId) && !revokedOwners.has(ownerId)) {
      throw Error("An owner disappeared without a deletion record.");
    }
  }
  for (const ownerId of currentOwners) {
    if (revokedOwners.has(ownerId)) {
      throw Error("Deleted records must be finalized before capture.");
    }
  }
  const changed = new Map();
  for (const space of delta.spaces) {
    if (changed.has(space.owner_id)) fail();
    changed.set(space.owner_id, space);
  }
  const grouped = new Map();
  for (const receipt of delta.receipts) {
    if (!changed.has(receipt.owner_id)) fail();
    if (!grouped.has(receipt.owner_id)) grouped.set(receipt.owner_id, []);
    grouped.get(receipt.owner_id).push(receipt);
  }
  const owners = [], seen = new Set();
  let uploadedBytes = 0, changedOwners = 0;
  for (const marker of delta.markers) {
    if (seen.has(marker.owner_id)) fail();
    seen.add(marker.owner_id);
    const previousRef = old.get(marker.owner_id);
    let ref;
    if (needsOwnerCapture(marker, previousRef, capturedAt) || forceRefresh) {
      const space = changed.get(marker.owner_id);
      if (!space) fail();
      ref = await storeOwner({
        store,
        key,
        recoveryId,
        marker,
        space,
        receipts: grouped.get(marker.owner_id) ?? [],
        createdAt: delta.createdAt,
        now: clock(),
      });
      changed.delete(marker.owner_id);
      uploadedBytes += ref.bytes;
      changedOwners++;
    } else {
      if (changed.has(marker.owner_id)) fail();
      ref = previousRef;
    }
    await verifyOwnerReference({ store, ref, now: clock() });
    owners.push(ref);
  }
  if (changed.size) fail();
  const manifest = {
    format: "hisaab-recovery-manifest",
    version: 1,
    recoveryId,
    createdAt: delta.createdAt,
    owners,
    revocations: delta.revocations,
  };
  validateManifest(manifest, recoveryId, clock());
  const expiresAt = new Date(capturedAt + recoveryPolicy.retentionMs)
    .toISOString();
  const objectKey = `${
    archiveLocation(recoveryId).snapshots
  }${capturedAt}-${randomUUID()}.hisaab-service`;
  const bytes = seal({
    format: "hisaab-recovery-archive",
    version: 2,
    recoveryId,
    expiresAt,
    manifest,
  }, key);
  await store.put(objectKey, bytes, { absent: true });
  const remote = await store.get(objectKey);
  if (!remote || hash(remote.bytes) !== hash(bytes)) fail();
  validateManifest(open(remote.bytes, key).manifest, recoveryId, clock());
  const removed = await pruneArchives({ store, recoveryId, now: clock() });
  if (clock() - capturedAt >= recoveryPolicy.warningAgeMs) {
    throw Error("Upload missed the freshness margin.");
  }
  const verifiedAt = new Date(clock()).toISOString();
  const head = {
    format: "hisaab-recovery-head",
    version: 2,
    recoveryId,
    checkpoint: delta.createdAt,
    expiresAt,
    verifiedAt,
    retentionVerifiedAt: verifiedAt,
    objectKey,
    sha256: hash(bytes),
  };
  await store.put(
    archiveLocation(recoveryId).head,
    seal(head, key),
    prior ? { etag: prior.etag } : { absent: true },
  );
  const result = await inspectArchive({ store, key, recoveryId, now: clock() });
  if (Date.parse(result.checkpoint) < capturedAt) fail();
  return {
    ...result,
    uploadedBytes: uploadedBytes + bytes.length,
    changedOwners,
    reusedOwners: owners.length - changedOwners,
    expiredRemoved: removed,
  };
}

export async function runBackup({ db, forceRefresh = false, ...options }) {
  return publishIncremental({
    ...options,
    forceRefresh,
    captureChanges: (previous, now) =>
      captureChanged(db, previous, now, { forceRefresh }),
  });
}

// This counter lives outside database snapshots. Failed restores burn a number;
// restoring the same checkpoint twice must never reuse the old device epoch.
export async function allocateRestoreEpoch(
  { store, key, recoveryId, snapshot },
) {
  checkpointAge(snapshot);
  await assertArchiveStorage(store);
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
