#!/usr/bin/env bash
# Appends the real live returns of each published strategy (days after the
# backtest, up to yesterday UTC) to the Stratboard realm. Run once a day in Git Bash:
#
#   bash scripts/append-live.sh
#
# Needs ../Astralyth-Undertow/.env (CoinGecko key) or ENV_FILE. Remembers what was
# already appended in data/live-state.json, so running it twice adds nothing twice.
# Overrides for a local test: PW, KEY, REALM, REMOTE, CHAINID, GNOHOME, GAS_FEE.
# STATE=live-state-mainnet.json keeps a separate record per network (file in data/).
# OFFLINE=1 appends from the cached data/live.json without fetching prices.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GNOKEY="${GNOKEY:-$HOME/go/bin/gnokey.exe}"
KEY="${KEY:-stratboard}"
REALM="${REALM:-gno.land/r/g10w3xps42kwrzuygz4uy4qewhp0sqlwyd7d6t26/stratboard2}"
REMOTE="${REMOTE:-https://rpc.latest.testnets.gno.land:443}"
CHAINID="${CHAINID:-onyx-1}"
# Onyx charges 1ugnot per 1,000 gas (query auth/gasprice), so 20M gas costs at
# least 20,000ugnot; 200,000ugnot leaves a 10x margin at 0.2 GNOT per call.
GAS_FEE="${GAS_FEE:-200000ugnot}"
ENV_FILE="${ENV_FILE:-$ROOT/../Astralyth-Undertow/.env}"
HOMEARG=(); [ -n "${GNOHOME:-}" ] && HOMEARG=(-home "$GNOHOME")
DATA="$ROOT/data"; command -v cygpath >/dev/null && DATA="$(cygpath -m "$DATA")"
STATE="${STATE:-live-state.json}"

# OFFLINE=1 skips the CoinGecko refresh and appends from the cached data/live.json
# (for networks whose TLS inspection breaks the fetch).
if [ "${OFFLINE:-}" = 1 ]; then
  echo "Offline: using the cached data/live.json"
else
  node --env-file="$ENV_FILE" "$ROOT/scripts/real-strategies.mjs" --live ${LIVE_TO:+--live-to $LIVE_TO} >/dev/null || exit 1
fi

# One line per strategy with new days: "<id>\t<last new day>\t<csv returns>\t<name>"
pending=$(node -e "
const fs = require('fs');
const live = require('$DATA/live.json');
let state = {}; try { state = JSON.parse(fs.readFileSync('$DATA/$STATE', 'utf8')); } catch {}
for (const s of live) {
  const k = s.days.map((d, i) => [d, s.returns[i]]).filter(([d]) => !state[s.id] || d > state[s.id]);
  if (k.length) console.log([s.id, k.at(-1)[0], k.map(x => x[1]).join(','), s.name].join('\t'));
}")
if [ -z "$pending" ]; then echo "Nothing new to append (live days are complete only after 00:00 UTC)."; exit 0; fi
echo "$pending" | awk -F'\t' '{ printf "%s: %d new day(s) up to %s\n", $4, split($3, a, ","), $2 }'

if [ -z "${PW:-}" ]; then read -rsp "gnokey password for '$KEY': " PW; echo; fi

while IFS=$'\t' read -r id last csv name; do
  echo "== $name"
  out=$(printf '%s\n' "$PW" | "$GNOKEY" maketx call "${HOMEARG[@]}" -insecure-password-stdin \
    -pkgpath "$REALM" -func AppendLive -args "$id" -args "$csv" \
    -gas-fee "$GAS_FEE" -gas-wanted 20000000 -broadcast -chainid "$CHAINID" -remote "$REMOTE" "$KEY" 2>&1)
  echo "$out" | grep -E "OK!|GAS USED|Data:|rror" | head -3
  if echo "$out" | grep -q "OK!"; then
    node -e "
const fs = require('fs'); const f = '$DATA/$STATE';
let s = {}; try { s = JSON.parse(fs.readFileSync(f, 'utf8')); } catch {}
s['$id'] = '$last'; fs.writeFileSync(f, JSON.stringify(s, null, 2));"
  fi
done <<< "$pending"
unset PW
