// Copies gno/ into dist/<addr>/ with the package paths rewritten from the local
// placeholder namespace (gno.land/{p,r}/stratboard/...) to your address
// namespace (gno.land/{p,r}/<g1addr>/...), ready for `gnokey maketx addpkg`.
//
//   node scripts/set-namespace.mjs g1yourAddress... [stratboard2]
//
// A published realm cannot be replaced, so a fixed realm goes to a new name
// (gno.land/r/<addr>/stratboard2, package stratboard2). Not a versioned
// .../stratboard/v2 path: Onyx deploys one but then fails every call to it.
import { cpSync, readFileSync, writeFileSync, readdirSync, statSync, rmSync } from "node:fs";
import { join, dirname } from "node:path";
import { fileURLToPath } from "node:url";

const addr = process.argv[2];
const realmName = process.argv[3] || "stratboard";
if (!/^stratboard[0-9]*$/.test(realmName)) {
  console.error("realm name must look like stratboard, stratboard2, ...");
  process.exit(1);
}
const realm = `gno.land/r/${addr}/${realmName}`;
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
      .replaceAll("gno.land/r/stratboard/stratboard", realm)
      .replace(/^package stratboard(\r?)$/m, `package ${realmName}$1`);
    if (next !== src) writeFileSync(p, next);
  }
};
rewrite(out);
console.log(`ready: ${out}\n  package: gno.land/p/${addr}/metrics\n  realm:   ${realm}`);
