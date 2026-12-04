// Runs through the official CLI in memory. Only these public routing/config
// fields may be checked; no Secret is accessed, printed or saved to a file.
const allowed = new Set([
  "HISAAB_CAPTURE_ENABLED",
  "HISAAB_RECOVERY_ID",
  "HISAAB_CONTROL_REGISTRY_ID",
  "HISAAB_CONTROL_ENDPOINT",
  "HISAAB_ARCHIVE_DRIVER",
  "HISAAB_JOURNAL_DRIVER",
  "HISAAB_B2_MODE",
  "HISAAB_B2_ACCOUNT_ID",
  "HISAAB_B2_BUCKET_ID",
  "HISAAB_B2_KEY_ID",
  "HISAAB_ARCHIVE_CONTROL_ROLE",
  "HISAAB_JOURNAL_CONTROL_ROLE",
]);
try {
  if (process.argv.length !== 3 || process.argv[2].length > 8192) throw Error();
  const expected = JSON.parse(
    Buffer.from(process.argv[2], "base64").toString("utf8"),
  );
  const fields = Object.entries(expected);
  if (
    !fields.length || fields.length > allowed.size ||
    fields.some(([key, value]) =>
      !allowed.has(key) || typeof value !== "string" || value.length > 1024
    )
  ) throw Error();
  if (fields.some(([key, value]) => process.env[key] !== value)) throw Error();
  console.log(
    JSON.stringify({
      status: "verified-public-capture-config",
      fieldsVerified: fields.length,
      secretValuesRead: false,
    }),
  );
} catch {
  console.log(
    JSON.stringify({
      status: "public-capture-config-unverified",
      secretValuesRead: false,
    }),
  );
  process.exitCode = 1;
}
