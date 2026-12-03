// Small independent health envelopes only. This key cannot decrypt archives.
const encoder = new TextEncoder();
const uuid = /^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$/;
const fail = () => {
  throw Error("Recovery health unavailable.");
};
const hexBytes = (value) => {
  if (!/^[a-f0-9]{64}$/.test(value ?? "")) fail();
  return Uint8Array.from(value.match(/../g), (b) => parseInt(b, 16));
};
const to64 = (bytes) => btoa(String.fromCharCode(...bytes));
const from64 = (value) => {
  if (typeof value !== "string" || value.length > 4096) fail();
  let result;
  try {
    result = Uint8Array.from(atob(value), (c) => c.charCodeAt(0));
  } catch {
    fail();
  }
  if (result.length < 29 || to64(result) !== value) fail();
  return result;
};

function context(recoveryId, registryId) {
  if (
    !/^[a-z0-9][a-z0-9-]{2,62}$/.test(recoveryId ?? "") ||
    !uuid.test(registryId ?? "")
  ) fail();
  return encoder.encode(`hisaab-health-v1:${recoveryId}:${registryId}`);
}

export async function deriveHealthKey(archiveKey, recoveryId, registryId) {
  const key = await crypto.subtle.importKey(
    "raw",
    hexBytes(archiveKey),
    "HKDF",
    false,
    ["deriveBits"],
  );
  const bits = await crypto.subtle.deriveBits(
    {
      name: "HKDF",
      hash: "SHA-256",
      salt: context(recoveryId, registryId),
      info: encoder.encode("independent-health-only"),
    },
    key,
    256,
  );
  return [...new Uint8Array(bits)].map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

export function validateHealth(
  value,
  recoveryId,
  registryId,
  now = Date.now(),
) {
  context(recoveryId, registryId);
  const fields = [
    "format",
    "recoveryId",
    "registryId",
    "headEtag",
    "checkpoint",
    "retentionVerifiedAt",
    "fullVerifiedAt",
  ];
  if (
    !value || Object.keys(value).length !== fields.length ||
    fields.some((field) => !Object.hasOwn(value, field)) ||
    value.format !== "hisaab-health-v1" || value.recoveryId !== recoveryId ||
    value.registryId !== registryId || !uuid.test(value.headEtag ?? "") ||
    !Number.isSafeInteger(now)
  ) fail();
  const times = {};
  for (const field of ["checkpoint", "retentionVerifiedAt", "fullVerifiedAt"]) {
    if (field === "fullVerifiedAt" && value[field] === null) {
      times[field] = null;
      continue;
    }
    const parsed = typeof value[field] === "string"
      ? Date.parse(value[field])
      : NaN;
    if (
      !Number.isFinite(parsed) || parsed < 0 || parsed > now + 60000 ||
      new Date(parsed).toISOString() !== value[field]
    ) fail();
    times[field] = parsed;
  }
  if (times.retentionVerifiedAt < times.checkpoint) fail();
  return times;
}

export async function sealHealth(value, keyHex, now = Date.now()) {
  validateHealth(value, value.recoveryId, value.registryId, now);
  const aad = context(value.recoveryId, value.registryId);
  const iv = crypto.getRandomValues(new Uint8Array(12));
  const key = await crypto.subtle.importKey(
    "raw",
    hexBytes(keyHex),
    "AES-GCM",
    false,
    ["encrypt"],
  );
  const encrypted = new Uint8Array(
    await crypto.subtle.encrypt(
      { name: "AES-GCM", iv, additionalData: aad },
      key,
      encoder.encode(JSON.stringify(value)),
    ),
  );
  const result = new Uint8Array(12 + encrypted.length);
  result.set(iv);
  result.set(encrypted, 12);
  return to64(result);
}

export async function openHealth(
  value,
  keyHex,
  recoveryId,
  registryId,
  now = Date.now(),
) {
  const bytes = from64(value);
  const key = await crypto.subtle.importKey(
    "raw",
    hexBytes(keyHex),
    "AES-GCM",
    false,
    ["decrypt"],
  );
  const decoded = await crypto.subtle.decrypt(
    {
      name: "AES-GCM",
      iv: bytes.slice(0, 12),
      additionalData: context(recoveryId, registryId),
    },
    key,
    bytes.slice(12),
  );
  const result = JSON.parse(
    new TextDecoder("utf-8", { fatal: true }).decode(decoded),
  );
  validateHealth(result, recoveryId, registryId, now);
  return result;
}

export function healthStatus(value, headEtag, now = Date.now()) {
  const times = validateHealth(value, value.recoveryId, value.registryId, now);
  if (value.headEtag !== headEtag) return "head_changed";
  const age = Math.max(now - times.checkpoint, now - times.retentionVerifiedAt);
  if (age >= 3600000) return "overdue";
  if (age >= 2700000) return "warning";
  if (
    times.fullVerifiedAt === null || now - times.fullVerifiedAt >= 7 * 86400000
  ) {
    return "verification_required";
  }
  return "healthy";
}
