#!/usr/bin/env bash
# Seeds a running gnodev (scripts/dev.sh) with demo strategies, using local-only
# dev keys in .devkeys (gnodev's public test1 account + a throwaway "bob").
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
KH="$ROOT/.devkeys"; RPC=127.0.0.1:26657; PKG=gno.land/r/stratboard/stratboard
R() { node "$ROOT/scripts/demo-returns.mjs" "$@"; }
call() { local key=$1; shift; echo devpass | gnokey maketx call -home "$KH" -insecure-password-stdin \
  -pkgpath $PKG -gas-fee 1000000ugnot -gas-wanted 300000000 -broadcast -chainid dev -remote $RPC "$@" "$key" | grep -E "OK!|Error|error" | head -2; }
BOB=$(gnokey list -home "$KH" | grep ' bob ' | sed -E 's/.*addr: (g1[0-9a-z]+).*/\1/')
echo devpass | gnokey maketx send -home "$KH" -insecure-password-stdin -send 10000000000ugnot -to "$BOB" \
  -gas-fee 1000000ugnot -gas-wanted 2000000 -broadcast -chainid dev -remote $RPC test1 | grep -E "OK!|rror" | head -1
NOTE="Demo data (synthetic returns) for the local preview."
call test1 -func Publish -args "SOL trend 20/50 MA" -args "SOL/USDC" -args 365 -args "$(R 7 180 38 240)" -args "sha256:demo-sol-1d" -args "Long when the 20-day MA is above the 50-day MA. $NOTE"
call test1 -func Publish -args "BONK dip buyer (RSI14 < 30)" -args "BONK/SOL" -args 365 -args "$(R 11 120 60 520)" -args "" -args "Buys oversold closes, exits at the 10-day MA. $NOTE"
call test1 -func Publish -args "JUP 20-day breakout" -args "JUP/USDC" -args 365 -args "$(R 23 150 28 310)" -args "" -args "$NOTE"
call bob   -func Publish -args "Weekly SOL/BTC rotation" -args "SOL, BTC" -args 52 -args "$(R 31 52 90 420)" -args "" -args "Holds whichever of SOL or BTC had the stronger 4-week return. $NOTE"
# Live records, appended later: the trend strategy fades, the dip buyer holds up.
call test1 -func AppendLive -args 1 -args "$(R 101 60 -4 260)"
call test1 -func AppendLive -args 2 -args "$(R 103 45 52 490)"
call test1 -func AppendLive -args 3 -args "$(R 105 30 12 300)"
call bob -func Endorse -args 2
call bob -func Endorse -args 1
