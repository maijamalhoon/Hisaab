import {
  deriveHealthKey,
  openHealth,
  sealHealth,
} from "../../recovery/control/health.mjs";
import { inspectArchive } from "./recovery_archive.mjs";

// Only after authenticated archive readback and conditional head publication.
// Never reuse a HEAD-only check as a full verification; every active owner and
// receipt is hydrated/authenticated at least weekly, with scheduling margin.
export async function publishRecoveryHealth(
  {
    store,
    key,
    recoveryId,
    registryId,
    observed,
    clock = Date.now,
    inspect = inspectArchive,
  },
) {
  const healthKey = await deriveHealthKey(key, recoveryId, registryId);
  const priorCiphertext = await store.readHealth();
  const prior = priorCiphertext === null ? null : await openHealth(
    priorCiphertext,
    healthKey,
    recoveryId,
    registryId,
    clock(),
  );
  let fullVerifiedAt = prior?.fullVerifiedAt ?? null;
  let result = observed;
  if (
    fullVerifiedAt === null ||
    clock() - Date.parse(fullVerifiedAt) >= 7 * 86400000 - 3600000
  ) {
    result = await inspect({
      store,
      key,
      recoveryId,
      now: clock(),
      full: true,
    });
    fullVerifiedAt = new Date(clock()).toISOString();
  }
  const report = {
    format: "hisaab-health-v1",
    recoveryId,
    registryId,
    headEtag: result.headEtag,
    checkpoint: result.checkpoint,
    retentionVerifiedAt: result.retentionVerifiedAt,
    fullVerifiedAt,
  };
  const ciphertext = await sealHealth(report, healthKey, clock());
  await store.publishHealth(ciphertext);
  // Lost acknowledgement is handled by a new capture/re-read, not by blindly
  // publishing an older head again. Publication never changes financial data.
  const confirmed = await store.readHealth();
  if (confirmed !== ciphertext) {
    throw Error("Recovery health publication changed.");
  }
  return { fullVerifiedAt };
}
