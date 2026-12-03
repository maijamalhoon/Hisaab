import { readFileSync } from "node:fs";
import { X509Certificate } from "node:crypto";

// Public CA linked by Hisaab's owner-signed-in Database > SSL configuration.
// Trust applies only to this PostgreSQL client, never the OS or browser.
export const supabaseCaFingerprint =
  "80:70:25:AD:50:D4:ED:21:9D:2C:9C:7D:29:9C:00:4F:82:4E:B0:0C:F7:F6:5A:FE:F6:07:D0:7B:72:E6:CA:FA";
export function databaseTls({
  certificate = readFileSync(new URL("./certificates/supabase-prod-ca-2021.crt", import.meta.url)),
  now = Date.now(),
} = {}) {
  const cert = new X509Certificate(certificate);
  if (!cert.ca || cert.fingerprint256 !== supabaseCaFingerprint ||
    !cert.verify(cert.publicKey) || !Number.isFinite(now) ||
    now < Date.parse(cert.validFrom) || now >= Date.parse(cert.validTo)) {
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

export function databaseFailure(error, phase) {
  const codes = new Map([
    ["28P01", "authentication-rejected"],
    ["42501", "inventory-permission"],
    ["HISAAB_MIGRATION_MISMATCH", "migration-inventory-changed"],
    ...["SELF_SIGNED_CERT_IN_CHAIN", "DEPTH_ZERO_SELF_SIGNED_CERT",
      "UNABLE_TO_VERIFY_LEAF_SIGNATURE", "UNABLE_TO_GET_ISSUER_CERT_LOCALLY",
      "ERR_TLS_CERT_ALTNAME_INVALID", "CERT_HAS_EXPIRED"]
      .map(code => [code, "tls-certificate"]),
    ...["ECONNREFUSED", "ETIMEDOUT", "ENOTFOUND", "EAI_AGAIN", "ECONNRESET"]
      .map(code => [code, "network"]),
  ]);
  return {
    status: "database-operator-preflight-failed",
    phase: ["input", "TLS configuration", "TLS connection", "read-only inventory"].includes(phase) ? phase : "verification",
    code: phase === "input" ? "invalid-input" : codes.get(error?.code) ?? "verification-failed",
  };
}
