import { B2ArchiveVersions } from "./b2_archive_versions.mjs";
import fs from "node:fs/promises";
import path from "node:path";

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
  if (process.argv[2] === "--inventory") {
    const counts = { upload: 0, hide: 0, start: 0 };
    for (const prefix of [result.prefix + "owners/", result.prefix + "snapshots/"]) {
      for await (const item of store.versions(prefix)) counts[item.action]++;
    }
    result.allVersionInventory = counts;
  }
  let probe;
  if (process.argv[2] === "--probe") {
    phase = "disposable-probe";
    const directory = path.resolve(process.env.LOCALAPPDATA, "Hisaab", "Operations");
    if (typeof input.probeIntentPath !== "string" ||
      path.dirname(path.resolve(input.probeIntentPath)) !== directory ||
      !/^b2-probe-[a-f0-9-]{36}\.json$/.test(path.basename(input.probeIntentPath))) throw Error();
    let intent;
    probe = await store.probeEncryptedRoundTrip(async record => {
      intent = { status: "pending-disposable-b2-probe", createdAt: new Date().toISOString(),
        accountId: result.accountId, bucketId: result.bucketId, ...record };
      await fs.writeFile(input.probeIntentPath, JSON.stringify(intent), { flag: "wx" });
    });
    await fs.writeFile(input.probeIntentPath, JSON.stringify({ ...intent,
      status: "verified-and-removed-disposable-b2-probe", ...probe }));
  } else if (process.argv.length > 2 && process.argv[2] !== "--inventory") throw Error();
  process.stdout.write(
    JSON.stringify({ status: probe ? "verified-disposable-b2-probe" : "verified-private-b2",
      ...result, ...(probe ? { probe, financialDataUploaded: false } : {}) }) + "\n",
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
