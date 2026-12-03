import { B2ArchiveVersions } from "./b2_archive_versions.mjs";

// Read-only operator entry point. Credentials arrive over an anonymous local
// pipe, never command arguments/environment or a plaintext temporary file.
let store;
let phase = "read-input";
try {
  const chunks = [];
  let size = 0;
  for await (const chunk of process.stdin) {
    size += chunk.length;
    if (size > 65536) throw Error("Invalid input");
    chunks.push(chunk);
  }
  phase = "parse-input";
  const input = JSON.parse(Buffer.concat(chunks).toString("utf8"));
  phase = "construct-client";
  store = new B2ArchiveVersions({
    accountId: input.accountId,
    bucketId: input.bucketId,
    applicationKeyId: input.keyId,
    applicationKey: input.applicationKey,
    recoveryId: input.recoveryId,
    mode: input.role,
    signal: AbortSignal.timeout(45000),
  });
  phase = "provider-preflight";
  const result = await store.inspect();
  process.stdout.write(
    JSON.stringify({ status: "verified-private-b2", ...result }) + "\n",
  );
} catch (error) {
  const codes = new Map([
    ["B2 archive validation failed.", "validation"],
    ["B2 request failed.", "request"],
    ["B2 metadata could not be verified.", "metadata"],
  ]);
  const adapterLines = (typeof error?.stack === "string" ? error.stack : "")
    .split("\n").flatMap((line) => {
      const match = /b2_archive_versions\.mjs:(\d+):\d+/.exec(line);
      return match ? [Number(match[1])] : [];
    }).slice(0, 8);
  process.stdout.write(
    JSON.stringify({
      status: "failed-b2-inspect",
      phase,
      code: codes.get(error?.message) ?? "inspection-failed",
      adapterLines,
      checks: Object.fromEntries(
        Object.entries(error?.checks ?? {}).filter(([key, value]) =>
          /^[a-zA-Z]{1,40}$/.test(key) && typeof value === "boolean"
        ),
      ),
    }) + "\n",
  );
  process.stderr.write(
    "B2 read-only inspection failed. No secret was printed.\n",
  );
  process.exitCode = 1;
} finally {
  store?.close();
}
