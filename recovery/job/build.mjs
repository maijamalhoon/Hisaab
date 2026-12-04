import { build } from "esbuild";
import { fileURLToPath } from "node:url";
import path from "node:path";
import { copyFile, mkdir, readFile } from "node:fs/promises";
import { deploymentBoundary } from "./deployment-inputs.mjs";
const directory = path.dirname(fileURLToPath(import.meta.url));
const repository = path.resolve(directory, "../..");
const boundary = deploymentBoundary(
  repository,
  await readFile(path.join(repository, ".vercelignore"), "utf8"),
);
for (
  const file of [
    "package.json",
    "package-lock.json",
    "build.mjs",
    "deployment-inputs.mjs",
    "vercel.json",
  ]
) {
  boundary.assertIncluded(path.join(directory, file));
}
const certificate = path.join(
  repository,
  "supabase/operations/certificates/supabase-prod-ca-2021.crt",
);
boundary.assertIncluded(certificate);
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
  plugins: [boundary.plugin],
});
await mkdir(path.join(directory, "dist/certificates"), { recursive: true });
await copyFile(
  certificate,
  path.join(directory, "dist/certificates/supabase-prod-ca-2021.crt"),
);
