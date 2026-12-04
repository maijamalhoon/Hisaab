import assert from "node:assert/strict";
import test from "node:test";
import { sendHealthEmail, smtpConfiguration } from "../smtp.mjs";
import { alertConfiguration, alertFingerprint } from "../alerts.mjs";

const config = {
  user: "synthetic@smtp-brevo.com",
  key: "xsmtpsib-" + "x".repeat(32),
  from: "sender@example.com",
  to: "owner@example.com",
};
const message = {
  recoveryId: "synthetic",
  status: "overdue",
  now: Date.parse("2026-12-04T08:00:00Z"),
};
function peer(
  {
    greeting = "220 relay ready\r\n",
    ehlo = "250-relay\r\n250 AUTH PLAIN LOGIN\r\n",
    reject,
    opened = Promise.resolve(),
    hang = false,
  } = {},
) {
  let stream, closed = false;
  const writes = [];
  const enqueue = (text) => {
    for (const char of text) stream.enqueue(new TextEncoder().encode(char));
  };
  const socket = {
    opened,
    closed: Promise.resolve(),
    readable: new ReadableStream({
      start(controller) {
        stream = controller;
        if (!hang) enqueue(greeting);
      },
    }),
    writable: new WritableStream({
      write(value) {
        const text = new TextDecoder().decode(value);
        writes.push(text);
        if (text.startsWith("EHLO")) enqueue(ehlo);
        else if (text.startsWith("AUTH")) {
          enqueue(
            reject === "auth" ? "535 rejected\r\n" : "235 authenticated\r\n",
          );
        } else if (text.startsWith("MAIL") || text.startsWith("RCPT")) {
          enqueue("250 accepted\r\n");
        } else if (text === "DATA\r\n") enqueue("354 data\r\n");
        else enqueue(reject === "data" ? "554 rejected\r\n" : "250 queued\r\n");
      },
    }),
    async close() {
      if (!closed) {
        closed = true;
        stream.close();
      }
    },
  };
  const connector = (address, options) => {
    assert.deepEqual(address, { hostname: "smtp-relay.brevo.com", port: 465 });
    assert.deepEqual(options, { secureTransport: "on", allowHalfOpen: false });
    return socket;
  };
  return { connector, writes, isClosed: () => closed };
}

test("implicit TLS SMTP handles fragmented multiline replies and sends fixed operational fields", async () => {
  const p = peer();
  assert.equal(await sendHealthEmail(config, message, p), true);
  assert.ok(p.isClosed());
  assert.match(p.writes[1], /^AUTH PLAIN /);
  const body = p.writes.at(-1);
  assert.match(body, /Status: overdue/);
  assert.match(body, /Checked at: 2026-12-04T08:00:00.000Z/);
  assert.ok(!body.includes(config.key));
  assert.ok(!body.includes(config.user));
});

test("TLS failure sends no credentials; unsupported AUTH, malformed/oversized replies and SMTP rejections fail closed", async () => {
  for (
    const options of [
      { opened: Promise.reject(Error("private TLS details")) },
      { ehlo: "250 AUTH LOGIN\r\n" },
      { greeting: "220-hello\r\n250 wrong\r\n" },
      { greeting: "220 " + "x".repeat(511) + "\r\n" },
      { greeting: "220 bad\nline\r\n" },
      { reject: "auth" },
      { reject: "data" },
    ]
  ) {
    const p = peer(options);
    await assert.rejects(
      sendHealthEmail(config, message, p),
      /^Error: Health email unavailable\.$/,
    );
    assert.ok(p.isClosed());
    if (options.opened) assert.equal(p.writes.length, 0);
  }
});

test("timeout closes a stalled socket and malformed settings never connect", async () => {
  const p = peer({ hang: true });
  await assert.rejects(
    sendHealthEmail(config, message, { ...p, timeoutMs: 15 }),
  );
  assert.ok(p.isClosed());
  for (
    const invalid of [
      { ...config, from: "sender@example.com\r\nBcc: victim@example.com" },
      { ...config, key: "xkeysib-wrong-provider" },
      { ...config, host: "attacker.example" },
    ]
  ) {
    assert.equal(
      smtpConfiguration({ HISAAB_HEALTH_SMTP: JSON.stringify(invalid) }),
      null,
    );
    await assert.rejects(sendHealthEmail(invalid, message, {
      connector() {
        assert.fail("must not connect");
      },
    }));
  }
});

test("SMTP acknowledgement fingerprint binds key and destination; invalid provider cannot fall back to webhook", async () => {
  const env = {
    HISAAB_HEALTH_ALERT_PROVIDER: "smtp",
    HISAAB_HEALTH_SMTP: JSON.stringify(config),
  };
  const fingerprint = await alertFingerprint(env);
  assert.match(fingerprint, /^[a-f0-9]{64}$/);
  for (
    const changed of [{ ...config, to: "other@example.com" }, {
      ...config,
      key: "xsmtpsib-" + "y".repeat(32),
    }]
  ) {
    assert.notEqual(
      await alertFingerprint({
        ...env,
        HISAAB_HEALTH_SMTP: JSON.stringify(changed),
      }),
      fingerprint,
    );
  }
  assert.equal(
    alertConfiguration({ ...env, HISAAB_HEALTH_SMTP: "broken" }),
    null,
  );
  assert.equal(
    alertConfiguration({ ...env, HISAAB_HEALTH_ALERT_PROVIDER: "invalid" }),
    null,
  );
});
