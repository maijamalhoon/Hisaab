import assert from "node:assert/strict";
import test from "node:test";
import { installHealthSmtp } from "../smtp-secrets.mjs";
const config = {
  recoveryId: "dbabgqndqrfsjusljmmo",
  registryId: "656a2090-8e8a-440e-83a9-cf3127cc5a66",
  endpoint: "https://hisaab-control.jamalarain186.workers.dev",
  smtp: {
    user: "test@smtp-brevo.com",
    key: "xsmtpsib-" + "x".repeat(32),
    from: "sender@example.com",
    to: "owner@example.com",
  },
  tokens: { operator: "never-forward-this" },
  archiveKey: "never-forward-this-either",
};
test("SMTP staging forwards only the complete send-only route to the pinned Worker; no automatic tick or email", async () => {
  const calls = [];
  const result = await installHealthSmtp(config, {
    put: async (...args) => calls.push(args),
  });
  assert.deepEqual(calls, [
    ["HISAAB_HEALTH_SMTP", JSON.stringify(config.smtp)],
    ["HISAAB_HEALTH_ALERT_PROVIDER", "smtp"],
  ]);
  assert.equal(result.monitorActivationRequested, false);
  assert.equal(result.testEmailSentByThisStep, false);
  assert.ok(!JSON.stringify(result).includes(config.smtp.key));
  for (
    const changed of [{ recoveryId: "foreign" }, { registryId: "foreign" }, {
      endpoint: "https://foreign.example",
    }, { smtp: { ...config.smtp, to: "bad\r\nrecipient" } }]
  ) {
    await assert.rejects(installHealthSmtp({ ...config, ...changed }, {
      put() {
        assert.fail("Invalid input must never forward credentials");
      },
    }));
  }
});
