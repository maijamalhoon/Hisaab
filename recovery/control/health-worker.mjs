import { healthStatus, openHealth } from "./health.mjs";
import {
  alertConfiguration,
  alertFingerprint,
  sendHealthAlert,
} from "./alerts.mjs";

const unavailable = () => {
  throw Error("Recovery health unavailable.");
};
const headKey = (config) => `${config.prefix}latest.hisaab-service`;
const registryExists =
  `EXISTS (SELECT 1 FROM control_registry WHERE id=1 AND schema_version=1 AND recovery_id=? AND registry_id=?)`;

async function read(config) {
  // No Sessions API or replica/cache: all three bounded singleton reads are on
  // primary D1 in one statement, including the current immutable registry.
  const row = await config.db.prepare(`SELECT s.registry_id,
    h.head_etag AS reported_head, h.value, r.etag AS current_head,
    m.checked_at, m.head_etag AS monitored_head, m.status AS monitored_status,
    m.alert_at, m.alert_status, m.alert_ok, m.alert_config
    FROM control_registry s
    LEFT JOIN recovery_health h ON h.id=1
    LEFT JOIN control_records r ON r.key=? AND r.kind='head'
    LEFT JOIN recovery_monitor m ON m.id=1
    WHERE s.id=1 AND s.schema_version=1 AND s.recovery_id=? AND s.registry_id=?`)
    .bind(headKey(config), config.recoveryId, config.registryId).first();
  if (!row || row.registry_id !== config.registryId) unavailable();
  return row;
}

async function assess(row, config, env, now) {
  if (!row.value || !row.current_head) return "unavailable";
  const value = await openHealth(
    row.value,
    env.HISAAB_HEALTH_KEY,
    config.recoveryId,
    config.registryId,
    now,
  );
  if (row.reported_head !== value.headEtag) unavailable();
  return healthStatus(value, row.current_head, now);
}

export async function executeHealth(
  operation,
  input,
  role,
  config,
  env,
  now = Date.now(),
  request = fetch,
) {
  if (!["archive", "operator", "monitor"].includes(role)) {
    return Response.json({}, { status: 403 });
  }
  if (operation === "health-publish") {
    if (role === "monitor") return Response.json({}, { status: 403 });
    if (Object.keys(input).length !== 1 || typeof input.value !== "string") {
      unavailable();
    }
    const value = await openHealth(
      input.value,
      env.HISAAB_HEALTH_KEY,
      config.recoveryId,
      config.registryId,
      now,
    );
    // Compare current head atomically with publication. A losing/late capture
    // cannot overwrite the winner's health report or make a new head green.
    const row = await config.db.prepare(
      `INSERT INTO recovery_health(id,head_etag,value)
      SELECT 1,?,? WHERE ${registryExists} AND EXISTS
      (SELECT 1 FROM control_records WHERE key=? AND kind='head' AND etag=?)
      ON CONFLICT(id) DO UPDATE SET head_etag=excluded.head_etag,value=excluded.value
      RETURNING id`,
    ).bind(
      value.headEtag,
      input.value,
      config.recoveryId,
      config.registryId,
      headKey(config),
      value.headEtag,
    ).first();
    if (!row) {
      await read(config); // Invalid registry is not an ordinary CAS conflict.
      return Response.json({ conflict: true }, { status: 412 });
    }
    return Response.json({ published: true });
  }
  if (Object.keys(input).length) unavailable();
  const row = await read(config);
  if (operation === "health-alert-test") {
    if (role !== "operator") return Response.json({}, { status: 403 });
    // Explicit operator test sends the actual assessed status. It deliberately
    // writes neither scheduled-tick freshness nor alert-readiness evidence.
    const route = alertConfiguration(env);
    if (!route) unavailable();
    let observed;
    try {
      observed = await assess(row, config, env, now);
    } catch {
      observed = "unavailable";
    }
    if (
      !await sendHealthAlert(route, config.recoveryId, observed, now, request)
    ) unavailable();
    return Response.json({
      relayAccepted: true,
      status: observed,
      inboxVerified: false,
      monitorActivated: false,
      readinessUpdated: false,
    });
  }
  if (operation === "health-read") {
    return Response.json({ value: row.value ?? null });
  }
  let status;
  try {
    status = await assess(row, config, env, now);
  } catch {
    status = "unavailable";
  }
  const monitorFresh = env.HISAAB_HEALTH_MONITOR_ENABLED === "true" &&
    Number.isSafeInteger(row.checked_at) && row.checked_at <= now &&
    now - row.checked_at <= 600000 && row.monitored_head === row.current_head &&
    row.monitored_status === status;
  const alertConfig = await alertFingerprint(env);
  const alertsReady = alertConfig !== null && row.alert_ok === 1 &&
    row.alert_config === alertConfig;
  return Response.json({
    format: "hisaab-monitor-v1",
    status,
    checkedAt: row.checked_at === null
      ? null
      : new Date(row.checked_at).toISOString(),
    monitorFresh,
    alertsReady,
    ready: status === "healthy" && monitorFresh && alertsReady,
  });
}

export async function runHealthTick(
  config,
  env,
  now = Date.now(),
  request = fetch,
) {
  if (!Number.isSafeInteger(now)) unavailable();
  const row = await read(config);
  let status;
  try {
    status = await assess(row, config, env, now);
  } catch {
    status = "unavailable";
  }
  // Late or duplicate scheduled invocations must not move a newer tick back.
  await config.db.prepare(
    `INSERT INTO recovery_monitor(id,checked_at,head_etag,status)
    SELECT 1,?,?,? WHERE ${registryExists}
    ON CONFLICT(id) DO UPDATE SET checked_at=excluded.checked_at,
      head_etag=excluded.head_etag,status=excluded.status
    WHERE recovery_monitor.checked_at<=excluded.checked_at RETURNING id`,
  )
    .bind(now, row.current_head, status, config.recoveryId, config.registryId)
    .first();
  const url = alertConfiguration(env);
  if (!url) return { status, alertsReady: false };
  const alertConfig = await alertFingerprint(env);
  const needsAlert = status !== "healthy" || row.alert_status !== "healthy" ||
    row.alert_config !== alertConfig;
  if (!needsAlert) return { status, alertsReady: true };
  const lease = now + 120000;
  const claimed = await config.db.prepare(
    `UPDATE recovery_monitor SET alert_lease_until=?,alert_ok=0
    WHERE id=1 AND checked_at=? AND status=? AND alert_lease_until<=?
    AND (alert_at IS NULL OR alert_status<>? OR alert_at<=? OR alert_config IS NULL OR alert_config<>?) AND ${registryExists}
    RETURNING id`,
  ).bind(
    lease,
    now,
    status,
    now,
    status,
    now - 1800000,
    alertConfig,
    config.recoveryId,
    config.registryId,
  ).first();
  if (!claimed) return { status, alertsReady: true };
  let delivered = false;
  try {
    delivered = await sendHealthAlert(
      url,
      config.recoveryId,
      status,
      now,
      request,
    );
  } catch { /* Retry next tick; never log provider details. */ }
  await config.db.prepare(
    `UPDATE recovery_monitor SET alert_at=CASE WHEN ? THEN ? ELSE alert_at END,
    alert_status=CASE WHEN ? THEN ? ELSE alert_status END,alert_lease_until=0,alert_ok=?,alert_config=?
    WHERE id=1 AND alert_lease_until=? AND ${registryExists} RETURNING id`,
  )
    .bind(
      delivered ? 1 : 0,
      now,
      delivered ? 1 : 0,
      status,
      delivered ? 1 : 0,
      delivered ? alertConfig : null,
      lease,
      config.recoveryId,
      config.registryId,
    ).first();
  if (!delivered) unavailable();
  return { status, alertsReady: true };
}
