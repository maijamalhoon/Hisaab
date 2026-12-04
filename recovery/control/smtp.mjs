// Fixed relay and implicit TLS only. No plaintext or STARTTLS fallback.
const encoder = new TextEncoder();
const fail = () => {
  throw Error("Health email unavailable.");
};
const mailbox = (value) =>
  typeof value === "string" && value.length <= 254 &&
  /^[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}$/.test(value);
const statuses = new Set([
  "healthy",
  "warning",
  "overdue",
  "unavailable",
  "head_changed",
  "verification_required",
]);

export function smtpConfiguration(env) {
  let value;
  try {
    value = JSON.parse(env.HISAAB_HEALTH_SMTP);
  } catch {
    return null;
  }
  if (
    !value || Object.keys(value).sort().join(",") !== "from,key,to,user" ||
    ![value.from, value.to, value.user].every(mailbox) ||
    !value.user.toLowerCase().endsWith("@smtp-brevo.com") ||
    typeof value.key !== "string" ||
    !/^xsmtpsib-[!-~]{20,1024}$/.test(value.key)
  ) {
    return null;
  }
  return value;
}

// connector is injectable for protocol tests; production always uses workerd TLS.
export async function sendHealthEmail(config, message, {
  connector,
  timeoutMs = 8000,
} = {}) {
  if (
    !smtpConfiguration({ HISAAB_HEALTH_SMTP: JSON.stringify(config) }) ||
    !statuses.has(message.status) ||
    !Number.isSafeInteger(message.now) ||
    !/^[a-z0-9-]{1,64}$/.test(message.recoveryId ?? "")
  ) fail();
  let socket, reader, writer, timer;
  try {
    const operation = async () => {
      const connect = connector ?? (await import("cloudflare:sockets")).connect;
      socket = connect({ hostname: "smtp-relay.brevo.com", port: 465 }, {
        secureTransport: "on",
        allowHalfOpen: false,
      });
      socket.closed.catch(() => {});
      await socket.opened; // No bytes, including AUTH, before TLS succeeds.
      reader = socket.readable.getReader();
      writer = socket.writable.getWriter();
      let buffer = "", total = 0;
      const reply = async (expected) => {
        const lines = [];
        for (;;) {
          let end;
          while ((end = buffer.indexOf("\r\n")) < 0) {
            if (buffer.length > 510) fail();
            const { value, done } = await reader.read();
            if (
              done || !(value instanceof Uint8Array) ||
              (total += value.length) > 32768
            ) fail();
            for (const byte of value) {
              if (byte !== 13 && byte !== 10 && (byte < 32 || byte > 126)) {
                fail();
              }
            }
            buffer += new TextDecoder().decode(value);
          }
          const line = buffer.slice(0, end);
          buffer = buffer.slice(end + 2);
          if (
            line.length > 510 || !/^\d{3}[ -][ -~]*$/.test(line) ||
            Number(line.slice(0, 3)) !== expected || lines.length >= 64
          ) fail();
          lines.push(line.slice(4));
          if (line[3] === " ") return lines;
        }
      };
      const write = (line) => writer.write(encoder.encode(line + "\r\n"));
      const command = async (line, expected) => {
        await write(line);
        return reply(expected);
      };
      await reply(220);
      const capabilities = await command(
        "EHLO hisaab-control.jamalarain186.workers.dev",
        250,
      );
      if (!capabilities.some((line) => /^AUTH(?: |=).*\bPLAIN\b/i.test(line))) {
        fail();
      }
      await command(
        `AUTH PLAIN ${btoa(`\0${config.user}\0${config.key}`)}`,
        235,
      );
      await command(`MAIL FROM:<${config.from}>`, 250);
      await command(`RCPT TO:<${config.to}>`, 250);
      await command("DATA", 354);
      const checkedAt = new Date(message.now).toISOString();
      const body = [
        `From: Hisaab <${config.from}>`,
        `To: <${config.to}>`,
        `Subject: Hisaab recovery: ${message.status}`,
        `Date: ${new Date(message.now).toUTCString()}`,
        `Message-ID: <hisaab-health-${message.recoveryId}-${message.status}-${
          Math.floor(message.now / 300000)
        }@hisaab-control.jamalarain186.workers.dev>`,
        "MIME-Version: 1.0",
        "Content-Type: text/plain; charset=us-ascii",
        "Content-Transfer-Encoding: 7bit",
        "Auto-Submitted: auto-generated",
        "",
        "Hisaab recovery health",
        `Status: ${message.status}`,
        `Checked at: ${checkedAt}`,
        "This operational alert contains no financial records or sign-in codes.",
        "Healthy means the recorded checks passed; physical recovery testing is separate.",
        "",
        ".",
      ].join("\r\n");
      await command(body, 250); // Relay acceptance, not an Inbox receipt.
      return true;
    };
    return await Promise.race([
      operation(),
      new Promise((_, reject) => {
        timer = setTimeout(
          () => reject(Error("Health email unavailable.")),
          timeoutMs,
        );
      }),
    ]);
  } catch {
    fail();
  } finally {
    clearTimeout(timer);
    // Closing also interrupts a pending read/write after timeout. Never wait on
    // an unresponsive peer or let provider diagnostics escape into logs.
    if (socket) {
      try {
        Promise.resolve(socket.close()).catch(() => {});
      } catch { /* closed */ }
    }
    try {
      reader?.releaseLock();
    } catch { /* pending cancelled by close */ }
    try {
      writer?.releaseLock();
    } catch { /* pending cancelled by close */ }
  }
}
