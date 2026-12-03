import { build } from "esbuild";
import { fileURLToPath } from "node:url";
import path from "node:path";
import { mkdir } from "node:fs/promises";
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
