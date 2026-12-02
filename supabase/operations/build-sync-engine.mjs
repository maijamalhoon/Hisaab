import { spawnSync } from "node:child_process";
import { createHash } from "node:crypto";
import fs from "node:fs/promises";
import path from "node:path";
import { fileURLToPath } from "node:url";
const root = path.resolve(
  path.dirname(fileURLToPath(import.meta.url)),
  "../..",
);
const dart = process.env.DART_BIN ?? "dart";
const output = "supabase/functions/finance-sync/engine.js";
const result = spawnSync(dart, [
  "compile",
  "js",
  "-O2",
  "tool/sync_engine.dart",
  "-o",
  `../${output}`,
], { cwd: path.join(root, "app"), stdio: "inherit" });
if (result.error) throw result.error;
if (result.status !== 0) process.exit(result.status ?? 1);
const sources = [
  "app/lib/domain/ledger_engine.dart",
  "app/lib/domain/ledger_codec.dart",
  "app/lib/domain/ledger_commands.dart",
  "app/lib/domain/models.dart",
  "app/lib/domain/money.dart",
  "app/tool/sync_engine.dart",
];
const hash = async (file) =>
  createHash("sha256").update(
    (await fs.readFile(path.join(root, file), "utf8")).replace(/\r\n/g, "\n"),
  ).digest("hex");
const fingerprints = {};
for (const file of sources) fingerprints[file] = await hash(file);
const version = spawnSync(dart, ["--version"], { encoding: "utf8" });
await fs.writeFile(
  path.join(root, "supabase/functions/finance-sync/engine-manifest.json"),
  JSON.stringify(
    {
      protocol: 1,
      compiler:
        (version.stdout || version.stderr).match(/Dart SDK version: ([^ ]+)/)
          ?.[1] ?? "unknown",
      engineSha256: await hash(output),
      sources: fingerprints,
    },
    null,
    2,
  ) + "\n",
);
