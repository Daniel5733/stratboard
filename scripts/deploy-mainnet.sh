#!/usr/bin/env bash
# Deploys Stratboard to Gno.land mainnet (gnoland-1) with the same key that
# deployed it on the testnet, then publishes the five strategies. Run it in Git Bash:
#
#   bash scripts/deploy-mainnet.sh
#
# Paths on mainnet are permanent:
#   gno.land/p/<addr>/metrics      (package)
#   gno.land/r/<addr>/stratboard   (realm)
# Each step is skipped if already done, so a failed run can simply be repeated.
#
# Cost: mainnet charges 1ugnot per 1,000 gas and 100ugnot per byte of storage
# (deposit, locked while the data exists). On the Onyx testnet the same code and
# data took ~152 KB, so expect ~15 GNOT of deposit plus ~1-2 GNOT of gas.
# The script stops before sending anything if the balance is below MIN_GNOT.
#
# APPEND_LIVE=1 also appends, in one batch per strategy, the live days since
# each backtest ended (separate record in data/live-state-mainnet.json).
# Overrides (local test against gnodev): ADDR, KEY, REMOTE, CHAINID, GNOHOME,
# PW, MIN_GNOT, GNOWEB, YES=1 (skip the confirmation).
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GNOKEY="${GNOKEY:-$HOME/go/bin/gnokey.exe}"
ADDR="${ADDR:-g10w3xps42kwrzuygz4uy4qewhp0sqlwyd7d6t26}"
KEY="${KEY:-stratboard}"
REMOTE="${REMOTE:-https://rpc.gno.land:443}"
CHAINID="${CHAINID:-gnoland-1}"
GNOWEB="${GNOWEB:-https://gno.land}"
MIN_GNOT="${MIN_GNOT:-18}"
GAS_FEE="${GAS_FEE:-200000ugnot}"
PKG="gno.land/p/$ADDR/metrics"
REALM="gno.land/r/$ADDR/stratboard"
HOMEARG=(); [ -n "${GNOHOME:-}" ] && HOMEARG=(-home "$GNOHOME")

deployed() { "$GNOKEY" query vm/qfile -data "$1" -remote "$REMOTE" 2>/dev/null | grep -q "gnomod.toml"; }

# 0. Balance and confirmation, before the password is asked.
ugnot=$("$GNOKEY" query bank/balances/"$ADDR" -remote "$REMOTE" 2>/dev/null | sed -nE 's/^data: "?([0-9]+)ugnot.*/\1/p')
ugnot="${ugnot:-0}"
gnot=$(node -e "console.log(($ugnot / 1e6).toFixed(2))")
echo "Network:  $CHAINID ($REMOTE)"
echo "Deployer: $ADDR, balance $gnot GNOT"
echo "Package:  $PKG"
echo "Realm:    $REALM"
if node -e "process.exit($ugnot >= $MIN_GNOT * 1e6 ? 1 : 0)"; then
  echo "Balance below $MIN_GNOT GNOT: nothing was sent."; exit 1
fi
if [ "${YES:-}" != 1 ]; then
  read -rp "These paths are permanent. Type yes to deploy: " ok
  [ "$ok" = yes ] || { echo "Cancelled: nothing was sent."; exit 1; }
fi

node "$ROOT/scripts/set-namespace.mjs" "$ADDR" stratboard >/dev/null || exit 1
DIST="$ROOT/dist/$ADDR"; command -v cygpath >/dev/null && DIST="$(cygpath -m "$DIST")"

if [ -z "${PW:-}" ]; then read -rsp "gnokey password for '$KEY': " PW; echo; fi
export PW

addpkg() { # path dir
  if deployed "$1"; then echo "already deployed, skipping"; return 0; fi
  local out
  out=$(printf '%s\n' "$PW" | "$GNOKEY" maketx addpkg "${HOMEARG[@]}" -insecure-password-stdin \
    -pkgpath "$1" -pkgdir "$2" \
    -gas-fee "$GAS_FEE" -gas-wanted 100000000 -broadcast -chainid "$CHAINID" -remote "$REMOTE" "$KEY" 2>&1)
  echo "$out" | grep -E "OK!|GAS USED|STORAGE|rror" | head -5
  echo "$out" | grep -q "OK!" || { echo "$out" | tail -20; echo "Deploy of $1 failed: stopping here."; unset PW; exit 1; }
}

echo "== 1/4 deploy $PKG"
addpkg "$PKG" "$DIST/p/metrics"
echo "== 2/4 deploy $REALM"
addpkg "$REALM" "$DIST/r/stratboard"

echo "== 3/4 publish the strategies"
count=$("$GNOKEY" query vm/qeval -data "$REALM.Count()" -remote "$REMOTE" 2>/dev/null | sed -nE 's/^data: \(([0-9]+) int\).*/\1/p')
if [ "${count:-0}" -gt 0 ]; then
  echo "$count already published; publishing from number $((count + 1))"
fi
FROM="${count:-0}" GAS_FEE="$GAS_FEE" REALM="$REALM" KEY="$KEY" REMOTE="$REMOTE" CHAINID="$CHAINID" \
  bash "$ROOT/scripts/publish-real.sh" | grep -v "^Board:"

if [ "${APPEND_LIVE:-}" = 1 ]; then
  echo "== 4/4 append live days since each backtest ended"
  STATE=live-state-mainnet.json REALM="$REALM" KEY="$KEY" REMOTE="$REMOTE" CHAINID="$CHAINID" GAS_FEE="$GAS_FEE" \
    bash "$ROOT/scripts/append-live.sh"
else
  echo "== 4/4 live days: skipped (APPEND_LIVE=1 to add them)"
fi
unset PW
echo "Board: $GNOWEB/${REALM#gno.land/}"
