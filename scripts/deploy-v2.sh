#!/usr/bin/env bash
# Deploys the fixed realm to gno.land/r/<addr>/stratboard2 (a published realm
# cannot be replaced; Onyx fails calls to a versioned .../stratboard/v2 path), republishes the same four strategies and appends every
# live day since publication in one batch. Asks for the gnokey password once.
# Run it in Git Bash:
#
#   bash scripts/deploy-v2.sh
#
# The old realm stays online as the day-by-day record from 2026-12-05.
# Onyx charges 1ugnot per 1,000 gas: 0.2 GNOT per 100M-gas call is a 2x margin
# (about 1 GNOT for the whole run, plus the storage deposit).
# Overrides: ADDR, KEY, REMOTE, CHAINID, GNOHOME.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GNOKEY="${GNOKEY:-$HOME/go/bin/gnokey.exe}"
ADDR="${ADDR:-g10w3xps42kwrzuygz4uy4qewhp0sqlwyd7d6t26}"
KEY="${KEY:-stratboard}"
REMOTE="${REMOTE:-https://rpc.latest.testnets.gno.land:443}"
CHAINID="${CHAINID:-onyx-1}"
REALM="gno.land/r/$ADDR/stratboard2"
HOMEARG=(); [ -n "${GNOHOME:-}" ] && HOMEARG=(-home "$GNOHOME")
DATA="$ROOT/data"

node "$ROOT/scripts/set-namespace.mjs" "$ADDR" stratboard2 || exit 1
PKGDIR="$ROOT/dist/$ADDR/r/stratboard"; command -v cygpath >/dev/null && PKGDIR="$(cygpath -m "$PKGDIR")"

if [ -z "${PW:-}" ]; then read -rsp "gnokey password for '$KEY': " PW; echo; fi
export PW

echo "== 1/3 deploy $REALM"
if "$GNOKEY" query vm/qfile -data "$REALM" -remote "$REMOTE" 2>/dev/null | grep -q "gnomod.toml"; then
  echo "already deployed, skipping"
else
out=$(printf '%s\n' "$PW" | "$GNOKEY" maketx addpkg "${HOMEARG[@]}" -insecure-password-stdin \
  -pkgpath "$REALM" -pkgdir "$PKGDIR" \
  -gas-fee 200000ugnot -gas-wanted 100000000 -broadcast -chainid "$CHAINID" -remote "$REMOTE" "$KEY" 2>&1)
echo "$out" | grep -E "OK!|GAS USED|rror" | head -4
echo "$out" | grep -q "OK!" || { echo "$out" | tail -20; echo "Deploy failed: nothing else was sent."; unset PW; exit 1; }
fi

echo "== 2/3 publish the four strategies"
GAS_FEE=200000ugnot REALM="$REALM" KEY="$KEY" REMOTE="$REMOTE" CHAINID="$CHAINID" bash "$ROOT/scripts/publish-real.sh"

echo "== 3/3 append live days since publication"
[ -f "$DATA/live-state.json" ] && [ ! -f "$DATA/live-state-v1.json" ] && mv "$DATA/live-state.json" "$DATA/live-state-v1.json"
REALM="$REALM" KEY="$KEY" REMOTE="$REMOTE" CHAINID="$CHAINID" bash "$ROOT/scripts/append-live.sh"
unset PW
echo "Board v2: https://onyx.testnets.gno.land/${REALM#gno.land/}"
