import { putSecret } from "./health-secrets.mjs";
import { smtpConfiguration } from "./smtp.mjs";

export async function installHealthSmtp(config, { put = putSecret } = {}) {
  if (
    config.recoveryId !== "dbabgqndqrfsjusljmmo" ||
    config.registryId !== "656a2090-8e8a-440e-83a9-cf3127cc5a66" ||
    config.endpoint !== "https://hisaab-control.jamalarain186.workers.dev" ||
    !smtpConfiguration({ HISAAB_HEALTH_SMTP: JSON.stringify(config.smtp) })
  ) {
    throw Error("Wrong health SMTP destination.");
  }
  // A single atomic secret holds the complete relay route. Select it only
  // afterwards. Interrupted installation cannot combine two mailbox/key sets.
  await put("HISAAB_HEALTH_SMTP", JSON.stringify(config.smtp));
  await put("HISAAB_HEALTH_ALERT_PROVIDER", "smtp");
  return {
    status: "health-smtp-staged",
    recoveryId: config.recoveryId,
    registryId: config.registryId,
    monitorActivationRequested: false,
    scheduleActivationRequested: false,
    testEmailSentByThisStep: false,
    archiveKeySent: false,
    controlTokensSent: false,
  };
}
