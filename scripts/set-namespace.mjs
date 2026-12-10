// Copies gno/ into dist/<addr>/ with the package paths rewritten from the local
// placeholder namespace (gno.land/{p,r}/stratboard/...) to your address
// namespace (gno.land/{p,r}/<g1addr>/...), ready for `gnokey maketx addpkg`.
//
//   node scripts/set-namespace.mjs g1yourAddress... [v2]
//
// A published realm cannot be replaced, so a fixed realm goes to a versioned
// path (gno.land/r/<addr>/stratboard/v2, still package stratboard).
import { cpSync, readFileSync, writeFileSync, readdirSync, statSync, rmSync } from "node:fs";
import { join, dirname } from "node:path";
import { fileURLToPath } from "node:url";

const addr = process.argv[2];
const version = process.argv[3] || "";
if (version && !/^v[2-9][0-9]*$/.test(version)) {
  console.error("version must look like v2, v3, ...");
  process.exit(1);
}
const realm = `gno.land/r/${addr}/stratboard${version ? "/" + version : ""}`;
if (!/^g1[0-9a-z]{38}$/.test(addr || "")) {
  console.error("usage: node scripts/set-namespace.mjs <g1 address>");
  process.exit(1);
}
const root = join(dirname(fileURLToPath(import.meta.url)), "..");
const out = join(root, "dist", addr);
rmSync(out, { recursive: true, force: true });
cpSync(join(root, "gno"), out, { recursive: true });

const rewrite = (dir) => {
  for (const name of readdirSync(dir)) {
    const p = join(dir, name);
    if (statSync(p).isDirectory()) { rewrite(p); continue; }
    if (name.endsWith("_test.gno")) { rmSync(p); continue; } // tests stay local
    if (!/\.(gno|toml)$/.test(name)) continue;
    const src = readFileSync(p, "utf8");
    const next = src
      .replaceAll("gno.land/p/stratboard/metrics", `gno.land/p/${addr}/metrics`)
      .replaceAll("gno.land/r/stratboard/stratboard", realm);
    if (next !== src) writeFileSync(p, next);
  }
};
rewrite(out);
console.log(`ready: ${out}\n  package: gno.land/p/${addr}/metrics\n  realm:   ${realm}`);
