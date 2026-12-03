import { build } from "esbuild";
import { fileURLToPath } from "node:url";
import path from "node:path";
import { mkdir, copyFile } from "node:fs/promises";
const directory = path.dirname(fileURLToPath(import.meta.url));
await mkdir(path.join(directory, "public"), { recursive: true });
await build({
  absWorkingDir: directory,
  entryPoints: ["src/capture.mjs"],
  outfile: "dist/capture.mjs",
  bundle: true,
  platform: "node",
  target: "node24",
  format: "esm",
  packages: "external",
  sourcemap: false,
});
await mkdir(path.join(directory, "dist/certificates"), { recursive: true });
await copyFile(path.join(directory, "../../supabase/operations/certificates/supabase-prod-ca-2021.crt"),
  path.join(directory, "dist/certificates/supabase-prod-ca-2021.crt"));
