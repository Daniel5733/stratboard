#!/usr/bin/env bash
# Publishes the strategies in data/strategies.json (built by real-strategies.mjs)
# to the Stratboard realm. Asks for the gnokey password once. Run it in Git Bash:
#
#   bash scripts/publish-real.sh
#
# Overrides (for a local gnodev test): KEY, REALM, REMOTE, CHAINID, GNOHOME, GAS_FEE.
# FROM=3 publishes only from the 4th strategy on (after a failed run).
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GNOKEY="${GNOKEY:-$HOME/go/bin/gnokey.exe}"
KEY="${KEY:-stratboard}"
REALM="${REALM:-gno.land/r/g10w3xps42kwrzuygz4uy4qewhp0sqlwyd7d6t26/stratboard2}"
REMOTE="${REMOTE:-https://rpc.latest.testnets.gno.land:443}"
CHAINID="${CHAINID:-onyx-1}"
GAS_FEE="${GAS_FEE:-200000ugnot}"
HOMEARG=(); [ -n "${GNOHOME:-}" ] && HOMEARG=(-home "$GNOHOME")

JSON="$ROOT/data/strategies.json"; command -v cygpath >/dev/null && JSON="$(cygpath -m "$JSON")"

if [ -z "${PW:-}" ]; then read -rsp "gnokey password for '$KEY': " PW; echo; fi

n=$(node -e "console.log(require('$JSON').length)")
for ((i = ${FROM:-0}; i < n; i++)); do
  field() { node -e "process.stdout.write(String(require('$JSON')[$i]['$1']))"; }
  echo "== $(field name)"
  printf '%s\n' "$PW" | "$GNOKEY" maketx call "${HOMEARG[@]}" -insecure-password-stdin \
    -pkgpath "$REALM" -func Publish \
    -args "$(field name)" -args "$(field market)" -args "$(field periodsPerYear)" \
    -args "$(field returns)" -args "$(field dataHash)" -args "$(field notes)" \
    -gas-fee "$GAS_FEE" -gas-wanted 100000000 -broadcast -chainid "$CHAINID" -remote "$REMOTE" "$KEY" 2>&1 |
    grep -E "OK!|GAS USED|Data:|rror" | head -4
done
unset PW
echo "Board: https://onyx.testnets.gno.land/${REALM#gno.land/}"
