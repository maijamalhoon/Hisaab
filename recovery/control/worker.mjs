import { executeHealth, runHealthTick } from "./health-worker.mjs";

const roles = ["edge", "archive", "monitor", "operator"];
const hex = /^[a-f0-9]{64}$/;
const uuid = /^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$/;
const encoder = new TextEncoder();
const unavailable = () => {
  throw Error("Control unavailable");
};
const invalid = () => {
  throw new RequestFailure(400);
};
class RequestFailure extends Error {
  constructor(status) {
    super("Control request failed");
    this.status = status;
  }
}
const reply = (status, value = {}) =>
  Response.json(value, {
    status,
    headers: {
      "cache-control": "no-store",
      "x-content-type-options": "nosniff",
    },
  });

function configuration(env) {
  if (
    !/^[a-z0-9][a-z0-9-]{2,62}$/.test(env.HISAAB_RECOVERY_ID ?? "") ||
    !uuid.test(env.HISAAB_REGISTRY_ID ?? "") || !env.CONTROL_DB?.prepare ||
    !env.CONTROL_DB?.batch
  ) unavailable();
  let hashes;
  try {
    hashes = JSON.parse(env.HISAAB_ROLE_HASHES);
  } catch {
    unavailable();
  }
  if (
    !hashes || Object.keys(hashes).length !== roles.length ||
    roles.some((role) => !hex.test(hashes[role] ?? "")) ||
    new Set(Object.values(hashes)).size !== roles.length
  ) unavailable();
  return {
    db: env.CONTROL_DB,
    hashes,
    recoveryId: env.HISAAB_RECOVERY_ID,
    registryId: env.HISAAB_REGISTRY_ID,
    prefix: `hisaab/${env.HISAAB_RECOVERY_ID}/`,
  };
}

async function authenticate(request, config) {
  const match = /^Hisaab (edge|archive|monitor|operator):([a-f0-9]{64})$/
    .exec(request.headers.get("authorization") ?? "");
  if (!match) throw new RequestFailure(401);
  const actual = new Uint8Array(
    await crypto.subtle.digest("SHA-256", encoder.encode(match[2])),
  );
  const expected = config.hashes[match[1]].match(/../g).map((b) =>
    parseInt(b, 16)
  );
  let different = 0;
  for (let i = 0; i < 32; i++) different |= actual[i] ^ expected[i];
  if (different) throw new RequestFailure(401);
  return match[1];
}

async function body(request) {
  const length = request.headers.get("content-length");
  if (length !== null && (!/^\d+$/.test(length) || Number(length) > 32768)) {
    throw new RequestFailure(413);
  }
  if (!request.headers.get("content-type")?.startsWith("application/json")) {
    invalid();
  }
  const reader = request.body?.getReader();
  if (!reader) invalid();
  const chunks = [];
  let size = 0;
  try {
    while (true) {
      const { done, value } = await reader.read();
      if (done) break;
      size += value.length;
      if (size > 32768) {
        await reader.cancel();
        throw new RequestFailure(413);
      }
      chunks.push(value);
    }
  } finally {
    reader.releaseLock();
  }
  const bytes = new Uint8Array(size);
  let offset = 0;
  for (const chunk of chunks) {
    bytes.set(chunk, offset);
    offset += chunk.length;
  }
  let value;
  try {
    value = JSON.parse(new TextDecoder("utf-8", { fatal: true }).decode(bytes));
  } catch {
    invalid();
  }
  if (!value || typeof value !== "object" || Array.isArray(value)) invalid();
  return value;
}

function kindOf(key, config) {
  if (typeof key !== "string" || !key.startsWith(config.prefix)) invalid();
  const suffix = key.slice(config.prefix.length);
  if (suffix === "latest.hisaab-service") return "head";
  if (suffix === "restore-generation.hisaab-service") return "generation";
  if (suffix === "revocation-journal.hisaab-service") return "journal";
  if (/^revocations\/[a-f0-9]{64}\.hisaab-service$/.test(suffix)) {
    return "revocation";
  }
  if (/^archive-refs\/(?:\d{13}-)?[a-f0-9]{64}\.hisaab-service$/.test(suffix)) {
    return "reference";
  }
  invalid();
}

function permit(role, operation, kind) {
  if (operation === "read" || operation === "list") {
    if (role === "edge" && !["journal", "revocation"].includes(kind)) {
      throw new RequestFailure(403);
    }
    if (role === "edge" && operation === "list") throw new RequestFailure(403);
    return;
  }
  const allowed = operation === "create"
    ? {
      edge: ["revocation"],
      archive: ["head", "reference"],
      operator: ["journal", "generation"],
    }
    : operation === "cas"
    ? { archive: ["head"], operator: ["generation"] }
    : { archive: ["reference"] };
  if (!allowed[role]?.includes(kind)) throw new RequestFailure(403);
}

const registryWhere =
  "id = 1 AND schema_version = 1 AND recovery_id = ? AND registry_id = ?";
const registryExists =
  `EXISTS (SELECT 1 FROM control_registry WHERE ${registryWhere})`;
const registryStatement = (config) =>
  config.db.prepare(
    `SELECT schema_version, recovery_id, registry_id FROM control_registry WHERE ${registryWhere}`,
  ).bind(config.recoveryId, config.registryId);
function registryRow(row, config) {
  if (
    row?.schema_version !== 1 || row.recovery_id !== config.recoveryId ||
    row.registry_id !== config.registryId
  ) unavailable();
}
const liveRegistry = async (config) =>
  registryRow(await registryStatement(config).first(), config);

function recordValue(value) {
  if (
    typeof value !== "string" ||
    !/^(?:[A-Za-z0-9+/]{4})*(?:[A-Za-z0-9+/]{2}==|[A-Za-z0-9+/]{3}=)?$/.test(
      value,
    ) ||
    value.length < 4 || value.length > 21848
  ) invalid();
  let bytes;
  try {
    bytes = atob(value);
  } catch {
    invalid();
  }
  if (!bytes.length || bytes.length > 16384 || btoa(bytes) !== value) invalid();
  return value;
}

function storedRecord(row, config) {
  if (
    !row || kindOf(row.key, config) !== row.kind || !uuid.test(row.etag ?? "")
  ) unavailable();
  try {
    recordValue(row.value);
  } catch {
    unavailable();
  }
  return { key: row.key, etag: row.etag, value: row.value };
}

async function execute(operation, input, role, config) {
  if (operation === "inspect") {
    if (Object.keys(input).length) invalid();
    await liveRegistry(config);
    return reply(200, {
      format: "hisaab-control-v1",
      recoveryId: config.recoveryId,
      registryId: config.registryId,
      role,
      primaryReads: true,
      immutableRevocations: true,
    });
  }
  if (operation === "list") {
    if (Object.keys(input).some((key) => !["prefix", "after"].includes(key))) {
      invalid();
    }
    const kind = input.prefix === `${config.prefix}revocations/`
      ? "revocation"
      : input.prefix === `${config.prefix}archive-refs/`
      ? "reference"
      : invalid();
    permit(role, operation, kind);
    const after = input.after ?? "";
    if (after && kindOf(after, config) !== kind) invalid();
    // No Sessions API: these run on primary D1. A batch reads the live registry
    // and one indexed bounded page in the same transaction.
    const results = await config.db.batch([
      registryStatement(config),
      config.db.prepare(
        "SELECT key, kind, etag FROM control_records WHERE key >= ? AND key < ? AND key > ? ORDER BY key LIMIT 101",
      ).bind(input.prefix, `${input.prefix}~`, after),
    ]);
    if (
      results?.length !== 2 || results.some((result) => result.success !== true)
    ) unavailable();
    registryRow(results[0].results?.[0], config);
    const rows = results[1].results;
    if (
      !Array.isArray(rows) || rows.length > 101 ||
      rows.some((row) =>
        kindOf(row.key, config) !== kind || row.kind !== kind ||
        !uuid.test(row.etag ?? "")
      )
    ) unavailable();
    const keys = rows.slice(0, 100).map((row) => row.key);
    return reply(200, { keys, after: rows.length > 100 ? keys.at(-1) : null });
  }
  const fields = operation === "read"
    ? ["key"]
    : operation === "create"
    ? ["key", "value"]
    : operation === "cas"
    ? ["key", "value", "etag"]
    : ["key", "etag"];
  if (
    Object.keys(input).some((field) => !fields.includes(field)) ||
    fields.some((field) => !Object.hasOwn(input, field))
  ) invalid();
  const kind = kindOf(input.key, config);
  permit(role, operation, kind);
  if (operation === "read") {
    const row = await config.db.prepare(
      `SELECT s.schema_version, s.recovery_id, s.registry_id, r.key, r.kind, r.etag, r.value
       FROM control_registry s LEFT JOIN control_records r ON r.key = ?
       WHERE s.id = 1 AND s.schema_version = 1 AND s.recovery_id = ? AND s.registry_id = ?`,
    ).bind(input.key, config.recoveryId, config.registryId).first();
    registryRow(row, config);
    return row.key === null
      ? reply(404, { absent: true })
      : reply(200, storedRecord(row, config));
  }
  if (fields.includes("etag") && !uuid.test(input.etag ?? "")) invalid();
  if (fields.includes("value")) recordValue(input.value);
  await liveRegistry(config);
  const etag = crypto.randomUUID();
  let result;
  if (operation === "create") {
    result = await config.db.prepare(
      `INSERT INTO control_records (key, kind, etag, value)
       SELECT ?, ?, ?, ? WHERE ${registryExists}
       ON CONFLICT (key) DO NOTHING RETURNING key, kind, etag, value`,
    ).bind(
      input.key,
      kind,
      etag,
      input.value,
      config.recoveryId,
      config.registryId,
    ).first();
  } else if (operation === "cas") {
    result = await config.db.prepare(
      `UPDATE control_records SET etag = ?, value = ? WHERE key = ? AND kind = ? AND etag = ?
       AND ${registryExists} RETURNING key, kind, etag, value`,
    ).bind(
      etag,
      input.value,
      input.key,
      kind,
      input.etag,
      config.recoveryId,
      config.registryId,
    ).first();
  } else {
    result = await config.db.prepare(
      `DELETE FROM control_records WHERE key = ? AND kind = 'reference' AND etag = ?
       AND ${registryExists} RETURNING key`,
    ).bind(input.key, input.etag, config.recoveryId, config.registryId).first();
  }
  if (!result) {
    await liveRegistry(config); // Wrong/missing settings must not look like a normal conflict.
    return reply(412, { conflict: true });
  }
  return operation === "remove"
    ? reply(200, { removed: true })
    : reply(200, storedRecord(result, config));
}

export async function handleControlRequest(request, env) {
  try {
    const config = configuration(env), url = new URL(request.url);
    if (request.method !== "POST") return reply(405);
    if (
      url.protocol !== "https:" || url.search ||
      !/^\/v1\/(inspect|read|create|cas|list|remove|health|health-read|health-publish|health-alert-test)$/.test(url.pathname)
    ) return reply(404);
    const role = await authenticate(request, config);
    if (
      request.headers.get("x-hisaab-recovery-id") !== config.recoveryId ||
      request.headers.get("x-hisaab-registry-id") !== config.registryId
    ) unavailable();
    if (url.pathname.startsWith("/v1/health")) {
      const response = await executeHealth(url.pathname.slice(4), await body(request), role, config, env);
      response.headers.set("cache-control", "no-store");
      response.headers.set("x-content-type-options", "nosniff");
      return response;
    }
    return await execute(
      url.pathname.slice(4),
      await body(request),
      role,
      config,
    );
  } catch (error) {
    // No tokens, URLs, ciphertext, provider errors or private records in logs.
    return reply(error instanceof RequestFailure ? error.status : 503, {
      error: "Control request failed",
    });
  }
}

export async function handleHealthSchedule(event, env) {
  // A disabled/missing flag never starts monitoring or sends outbound alerts.
  if (env.HISAAB_HEALTH_MONITOR_ENABLED !== "true") return;
  if (event.cron !== "*/5 * * * *") unavailable();
  return runHealthTick(configuration(env), env);
}

export default { fetch: handleControlRequest, scheduled: handleHealthSchedule };
