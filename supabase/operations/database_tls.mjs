import { readFileSync } from "node:fs";
import { X509Certificate } from "node:crypto";

// Public CA linked by Hisaab's owner-signed-in Database > SSL configuration.
// Trust applies only to this PostgreSQL client, never the OS or browser.
export const supabaseCaFingerprint =
  "80:70:25:AD:50:D4:ED:21:9D:2C:9C:7D:29:9C:00:4F:82:4E:B0:0C:F7:F6:5A:FE:F6:07:D0:7B:72:E6:CA:FA";
export function databaseTls({
  certificate = readFileSync(
    new URL("./certificates/supabase-prod-ca-2021.crt", import.meta.url),
  ),
  now = Date.now(),
} = {}) {
  const cert = new X509Certificate(certificate);
  if (
    !cert.ca || cert.fingerprint256 !== supabaseCaFingerprint ||
    !cert.verify(cert.publicKey) || !Number.isFinite(now) ||
    now < Date.parse(cert.validFrom) || now >= Date.parse(cert.validTo)
  ) {
    throw Error("Database CA validation failed.");
  }
  return { ca: cert.toString(), rejectUnauthorized: true };
}

export function databaseConnectionOptions(connectionString) {
  const url = new URL(connectionString);
  if (!["postgres:", "postgresql:"].includes(url.protocol) || url.hash) {
    throw Error("Database connection validation failed.");
  }
  // pg parses URL query parameters after explicit options, so even verify-full
  // can replace the supplied CA. Reject override parameters; consume only the
  // equivalent verify-full declaration and keep the pinned TLS options.
  for (const [name, value] of url.searchParams) {
    if (name !== "sslmode" || value !== "verify-full") {
      throw Error("Database connection validation failed.");
    }
  }
  url.search = "";
  return { connectionString: url.toString(), ssl: databaseTls() };
}

// Provider-managed setup accepts one private password field. Construct the
// fixed restricted destination in memory so the owner need not assemble or
// percent-encode a credential-bearing URL. No operator credential is read.
export function archiveDatabaseConnectionString(env) {
  if (env.HISAAB_ARCHIVE_DATABASE_PASSWORD === undefined) {
    return env.HISAAB_OPERATIONS_DB_URL;
  }
  const password = env.HISAAB_ARCHIVE_DATABASE_PASSWORD;
  if (
    env.HISAAB_OPERATIONS_DB_URL !== undefined ||
    typeof password !== "string" || password.length < 16 ||
    !password.isWellFormed() ||
    new TextEncoder().encode(password).length > 4096 ||
    /[\u0000-\u001f\u007f]/u.test(password)
  ) {
    throw Error("Archive database configuration is not ready.");
  }
  const url = new URL(
    "postgresql://hisaab_archive_worker.dbabgqndqrfsjusljmmo@aws-0-ap-northeast-2.pooler.supabase.com:5432/postgres",
  );
  // URL.password leaves literal percent sequences intact; encode once before
  // assignment so pg decodes exactly the password the owner entered.
  url.password = encodeURIComponent(password);
  url.search = "sslmode=verify-full";
  return url.href;
}

export function databaseFailure(error, phase) {
  const codes = new Map([
    ["28P01", "authentication-rejected"],
    ["42501", "inventory-permission"],
    ["HISAAB_MIGRATION_MISMATCH", "migration-inventory-changed"],
    ...[
      "SELF_SIGNED_CERT_IN_CHAIN",
      "DEPTH_ZERO_SELF_SIGNED_CERT",
      "UNABLE_TO_VERIFY_LEAF_SIGNATURE",
      "UNABLE_TO_GET_ISSUER_CERT_LOCALLY",
      "ERR_TLS_CERT_ALTNAME_INVALID",
      "CERT_HAS_EXPIRED",
    ]
      .map((code) => [code, "tls-certificate"]),
    ...["ECONNREFUSED", "ETIMEDOUT", "ENOTFOUND", "EAI_AGAIN", "ECONNRESET"]
      .map((code) => [code, "network"]),
  ]);
  return {
    status: "database-operator-preflight-failed",
    phase:
      ["input", "TLS configuration", "TLS connection", "read-only inventory"]
          .includes(phase)
        ? phase
        : "verification",
    code: phase === "input"
      ? "invalid-input"
      : codes.get(error?.code) ?? "verification-failed",
  };
}
