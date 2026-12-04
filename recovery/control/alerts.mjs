import { sendHealthEmail, smtpConfiguration } from "./smtp.mjs";

export function alertConfiguration(env) {
  if (env.HISAAB_HEALTH_ALERT_PROVIDER === "smtp") {
    const smtp = smtpConfiguration(env);
    return smtp ? { kind: "smtp", smtp } : null;
  }
  if (
    env.HISAAB_HEALTH_ALERT_PROVIDER &&
    env.HISAAB_HEALTH_ALERT_PROVIDER !== "webhook"
  ) return null;
  let url;
  try {
    url = new URL(env.HISAAB_HEALTH_ALERT_URL);
  } catch {
    return null;
  }
  if (
    url.protocol !== "https:" || url.username || url.password || url.hash ||
    !/^[a-f0-9]{64}$/.test(env.HISAAB_HEALTH_ALERT_TOKEN ?? "")
  ) return null;
  return {
    kind: "webhook",
    url: url.href,
    token: env.HISAAB_HEALTH_ALERT_TOKEN,
  };
}

export async function alertFingerprint(env) {
  const config = alertConfiguration(env);
  if (!config) return null;
  const digest = await crypto.subtle.digest(
    "SHA-256",
    new TextEncoder().encode(
      // Preserve existing webhook acknowledgements; SMTP binds all four fields.
      config.kind === "webhook"
        ? `${env.HISAAB_HEALTH_ALERT_URL}\n${config.token}`
        : JSON.stringify([
          "smtp-v1",
          config.smtp.user,
          config.smtp.key,
          config.smtp.from,
          config.smtp.to,
        ]),
    ),
  );
  return [...new Uint8Array(digest)].map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

export async function sendHealthAlert(
  config,
  recoveryId,
  status,
  now,
  request = fetch,
  smtpOptions,
) {
  if (config.kind === "smtp") {
    return sendHealthEmail(
      config.smtp,
      { recoveryId, status, now },
      smtpOptions,
    );
  }
  const response = await request(config.url, {
    method: "POST",
    redirect: "error",
    headers: {
      authorization: `Bearer ${config.token}`,
      "content-type": "application/json",
      "cache-control": "no-store",
      "idempotency-key": `hisaab-health:${recoveryId}:${status}:${
        Math.floor(now / 300000)
      }`,
    },
    body: JSON.stringify({
      event: "hisaab-recovery-health",
      status,
      checkedAt: new Date(now).toISOString(),
    }),
    signal: AbortSignal.timeout(8000),
  });
  const delivered = response.ok;
  await response.body?.cancel();
  return delivered;
}
