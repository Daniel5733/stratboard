// Deterministic synthetic returns (basis points) for local demos. Not real trading results.
// Usage: node scripts/demo-returns.mjs <seed> <n> <meanBp> <stdBp>
const [seed, n, mean, std] = process.argv.slice(2).map(Number);
let s = seed >>> 0;
const rnd = () => ((s = (s * 1664525 + 1013904223) >>> 0) / 2 ** 32);
const gauss = () => Math.sqrt(-2 * Math.log(rnd() || 1e-9)) * Math.cos(2 * Math.PI * rnd());
const out = [];
for (let i = 0; i < n; i++) out.push(Math.max(-9000, Math.min(20000, Math.round(mean + std * gauss()))));
console.log(out.join(","));
