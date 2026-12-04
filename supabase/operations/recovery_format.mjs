import { createHash } from "node:crypto";

const day = 86400000;
export const recoveryPolicy = Object.freeze({
  intervalMs: 15 * 60000,
  warningAgeMs: 45 * 60000,
  maximumAgeMs: 60 * 60000,
  retentionMs: 29 * day,
  ownerRefreshMs: 7 * day,
});
export const hash = (bytes) => createHash("sha256").update(bytes).digest("hex");
export const fail = () => {
  throw Error("Recovery archive validation failed.");
};
export const timestamp = (value, now, allowFuture = false) => {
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
    owners: `${prefix}owners/`,
    head: `${prefix}latest.hisaab-service`,
  };
}
export function objectTime(objectKey, prefix) {
  if (typeof objectKey !== "string" || !objectKey.startsWith(prefix)) fail();
  const match = /^(\d{13})-[a-f0-9-]{36}\.hisaab-service$/.exec(
    objectKey.slice(prefix.length),
  );
  if (!match) fail();
  return Number(match[1]);
}
