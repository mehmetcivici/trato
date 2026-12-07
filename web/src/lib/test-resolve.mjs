import { existsSync, statSync } from "node:fs";
import { fileURLToPath, pathToFileURL } from "node:url";
import path from "node:path";

const SRC = fileURLToPath(new URL("../", import.meta.url));

function tryFile(base) {
  for (const cand of [base, `${base}.ts`, path.join(base, "index.ts")]) {
    if (existsSync(cand) && statSync(cand).isFile()) return cand;
  }
  return null;
}

export async function resolve(specifier, context, next) {
  let base = null;
  if (specifier.startsWith("@/")) base = path.join(SRC, specifier.slice(2));
  else if ((specifier.startsWith("./") || specifier.startsWith("../")) && context.parentURL?.startsWith("file:")) {
    base = path.resolve(path.dirname(fileURLToPath(context.parentURL)), specifier);
  }
  if (base) {
    const hit = tryFile(base);
    if (hit && hit.endsWith(`${path.sep}data${path.sep}types.ts`)) return next(new URL("./test-data-types-stub.mjs", import.meta.url).href, context);
    if (hit) return next(pathToFileURL(hit).href, context);
  }
  return next(specifier, context);
}
