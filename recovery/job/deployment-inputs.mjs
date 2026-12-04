import path from "node:path";
import fs from "node:fs/promises";
import ignore from "ignore";

// Apply the real deployment boundary to every source loaded by esbuild. A local
// checkout contains files the provider never receives; a normal local bundle
// alone therefore cannot establish that the deployed build is complete.
export function deploymentBoundary(root, rules) {
  const filter = ignore().add(rules);
  function relative(file) {
    const value = path.relative(root, file).split(path.sep).join("/");
    if (!value || value.startsWith("../") || path.isAbsolute(value)) {
      throw Error("Private build source is outside the reviewed repository.");
    }
    return value;
  }
  const assertIncluded = (file) => {
    const name = relative(file);
    if (filter.ignores(name)) {
      throw Error(`Private deployment excludes required source: ${name}`);
    }
  };
  return {
    ignores: (name) => filter.ignores(name),
    assertIncluded,
    plugin: {
      name: "reviewed-private-deployment-inputs",
      setup(build) {
        build.onLoad({ filter: /.*/ }, async ({ path: file }) => {
          assertIncluded(file);
          const extension = path.extname(file);
          const loader = [".js", ".mjs", ".cjs"].includes(extension)
            ? "js"
            : extension === ".ts"
            ? "ts"
            : extension === ".json"
            ? "json"
            : null;
          if (!loader) throw Error("Private source loader requires review.");
          return { contents: await fs.readFile(file, "utf8"), loader };
        });
      },
    },
  };
}
