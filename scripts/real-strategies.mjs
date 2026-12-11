// Builds real backtests from CoinGecko daily closes and prints the Stratboard
// arguments for each strategy (returns in basis points, one per day).
//
//   node --env-file=<path to .env with COINGECKO_API_KEY, COINGECKO_PLAN> scripts/real-strategies.mjs [--end 2026-12-05] [--days 365]
//
// Writes data/strategies.json (args to publish) and data/prices-<coin>.json
// (raw closes, kept out of git). Rules are long-or-flat, decided on the close
// of day t and earning the close-to-close return of day t+1, with a 10 bp cost
// per position change.
import { writeFileSync, readFileSync, mkdirSync } from "node:fs";
import { createHash } from "node:crypto";

const args = process.argv.slice(2);
const opt = (k, d) => { const i = args.indexOf(`--${k}`); return i >= 0 ? args[i + 1] : d; };
const END_BACKTEST = opt("end", "2026-12-04");
// Strategy 5 (PYTH) was added on 2026-12-11 with its own backtest, ending the day
// before it was published, so its live record starts on 2026-12-11.
const END_BACKTEST_5 = "2026-12-10";
// Live mode: also compute the days after the backtest, up to yesterday (UTC).
const LIVE = args.includes("--live");
const yesterday = new Date(Date.now() - 864e5).toISOString().slice(0, 10);
const END = LIVE ? opt("live-to", yesterday) : [END_BACKTEST, END_BACKTEST_5].sort().at(-1);
const DAYS = Number(opt("days", 365));
const COST_BP = 10;

const key = process.env.COINGECKO_API_KEY;
if (!key) throw new Error("COINGECKO_API_KEY missing (pass --env-file)");
const pro = (process.env.COINGECKO_PLAN || "demo") !== "demo";
const base = pro ? "https://pro-api.coingecko.com/api/v3" : "https://api.coingecko.com/api/v3";
const headers = pro ? { "x-cg-pro-api-key": key } : { "x-cg-demo-api-key": key };

async function closes(coin) {
  const url = `${base}/coins/${coin}/market_chart?vs_currency=usd&days=${DAYS + 80}&interval=daily`;
  const res = await fetch(url, { headers });
  if (!res.ok) throw new Error(`${coin}: HTTP ${res.status}`);
  const { prices } = await res.json();
  // One close per UTC day (CoinGecko's daily points are at 00:00 UTC = previous day's close).
  const byDay = new Map();
  for (const [t, p] of prices) byDay.set(new Date(t - 1).toISOString().slice(0, 10), p);
  const days = [...byDay.keys()].filter((d) => d <= END).sort();
  return days.map((d) => ({ d, p: byDay.get(d) }));
}

const sma = (xs, i, n) => (i + 1 < n ? NaN : xs.slice(i + 1 - n, i + 1).reduce((a, b) => a + b, 0) / n);
function rsi(xs, i, n = 14) {
  if (i < n) return NaN;
  let up = 0, dn = 0;
  for (let k = i - n + 1; k <= i; k++) { const ch = xs[k] - xs[k - 1]; ch > 0 ? (up += ch) : (dn -= ch); }
  return dn === 0 ? 100 : 100 - 100 / (1 + up / dn);
}

// Runs a position rule over the last DAYS days; returns bp per day.
function run(series, rule, endBacktest = END_BACKTEST) {
  const px = series.map((x) => x.p);
  const btEnd = series.findIndex((x) => x.d === endBacktest);
  const start = (btEnd >= 0 ? btEnd : px.length - 1) - DAYS;
  let pos = 0;
  const out = [];
  for (let i = start; i < px.length - 1; i++) {
    const next = rule(px, i, pos);
    const cost = next !== pos ? COST_BP : 0;
    pos = next;
    const r = pos ? (px[i + 1] / px[i] - 1) * 1e4 : 0;
    out.push(Math.max(-10000, Math.round(r - cost)));
  }
  const days = series.slice(start + 1).map((x) => x.d);
  return { returns: out, days, from: days[0], to: days[DAYS - 1] };
}

const sharpe = (r) => {
  const m = r.reduce((a, b) => a + b, 0) / r.length;
  const sd = Math.sqrt(r.reduce((a, b) => a + (b - m) ** 2, 0) / (r.length - 1));
  return sd ? (m / sd) * Math.sqrt(365) : 0;
};

mkdirSync(new URL("../data/", import.meta.url), { recursive: true });
const coins = { SOL: "solana", BONK: "bonk", JUP: "jupiter-exchange-solana", PYTH: "pyth-network" };
const data = {};
for (const [sym, id] of Object.entries(coins)) {
  data[sym] = await closes(id);
  const raw = JSON.stringify(data[sym]);
  writeFileSync(new URL(`../data/prices-${sym}.json`, import.meta.url), raw);
  data[sym].hash = "sha256:" + createHash("sha256").update(raw).digest("hex");
}

const trend = (f, s) => (px, i) => (sma(px, i, f) > sma(px, i, s) ? 1 : 0);
const dip = (level) => (px, i, pos) => (pos ? (px[i] > sma(px, i, 10) ? 0 : 1) : rsi(px, i) < level ? 1 : 0);
const breakout = (px, i, pos) => {
  const hi = Math.max(...px.slice(i - 20, i)), lo = Math.min(...px.slice(i - 10, i));
  return pos ? (px[i] < lo ? 0 : 1) : px[i] > hi ? 1 : 0;
};

// The "optimised" strategy: pick the best MA pair on the same data it is shown on.
let best = null;
for (const f of [3, 5, 8, 10, 13, 15, 20]) for (const s of [21, 30, 40, 50, 60, 80, 100]) {
  const r = run(data.SOL, trend(f, s)).returns.slice(0, DAYS);
  const sh = sharpe(r);
  if (!best || sh > best.sh) best = { f, s, sh };
}

const span = (x) => `${x.from} to ${x.to}, daily closes from CoinGecko, long or flat, 10 bp cost per switch.`;
const S = [];
const add = (name, market, sym, rule, notes, endBacktest) => {
  const r = run(data[sym], rule, endBacktest);
  const bt = r.returns.slice(0, DAYS);
  S.push({ id: String(S.length + 1), name, market, periodsPerYear: 365, returns: bt.join(","), dataHash: data[sym].hash,
    notes: `${notes} Backtest ${span(r)}`, sharpe: sharpe(bt).toFixed(2),
    live: r.returns.slice(DAYS), liveDays: r.days.slice(DAYS) });
};
add("SOL trend 20/50 MA", "SOL/USD", "SOL", trend(20, 50), "Long while the 20-day MA is above the 50-day MA.");
add(`SOL trend ${best.f}/${best.s} MA (grid-optimised)`, "SOL/USD", "SOL", trend(best.f, best.s),
  `Best of 49 MA pairs on this same year of data: the textbook way to overfit.`);
add("BONK dip buyer (RSI14 < 30)", "BONK/USD", "BONK", dip(30), "Buys when the 14-day RSI closes below 30, exits on a close above the 10-day MA.");
add("JUP 20-day breakout", "JUP/USD", "JUP", breakout, "Buys a close above the 20-day high, exits on a close below the 10-day low.");
add("PYTH dip buyer (RSI14 < 35)", "PYTH/USD", "PYTH", dip(35),
  "Buys when the 14-day RSI closes below 35, exits on a close above the 10-day MA. Published 2026-12-11 while in a position.", END_BACKTEST_5);

if (LIVE) {
  // The backtest part must match what was published, or the live days are not a continuation of it.
  const published = JSON.parse(readFileSync(new URL("../data/strategies.json", import.meta.url), "utf8"));
  for (const [i, s] of S.entries()) {
    if (!published[i]) continue; // not published yet
    if (published[i].returns !== s.returns) throw new Error(`${s.name}: backtest differs from the published one (data revised?)`);
  }
  const live = S.map((s) => ({ id: s.id, name: s.name, days: s.liveDays, returns: s.live }));
  writeFileSync(new URL("../data/live.json", import.meta.url), JSON.stringify(live, null, 2));
  for (const l of live) console.log(`${l.id} ${l.name}: ${l.days.map((d, k) => `${d} ${l.returns[k]}`).join(", ")}`);
} else {
  writeFileSync(new URL("../data/strategies.json", import.meta.url), JSON.stringify(S, null, 2));
  for (const s of S) console.log(`${s.sharpe.padStart(6)}  ${s.name}  (${s.returns.split(",").length} days)`);
}
