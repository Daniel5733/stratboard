#!/usr/bin/env bash
# Starts gnodev with Stratboard loaded, from inside the gno-mainnet examples
# tree (same workaround as test.sh). Open http://localhost:8888/r/stratboard/stratboard
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GNO_SRC="${GNO_SRC:-$HOME/src/gno-mainnet}"
EX="$GNO_SRC/examples/gno.land"
rm -rf "$EX/p/stratboard" "$EX/r/stratboard"
mkdir -p "$EX/p/stratboard" "$EX/r/stratboard"
cp -r "$ROOT/gno/p/metrics" "$EX/p/stratboard/metrics"
cp -r "$ROOT/gno/r/stratboard" "$EX/r/stratboard/stratboard"
rm -f "$EX"/r/stratboard/stratboard/*_test.gno "$EX"/p/stratboard/metrics/*_test.gno
export GNOROOT="$GNO_SRC"
cd "$GNO_SRC/examples"
exec gnodev "$@" ./gno.land/p/stratboard/metrics ./gno.land/r/stratboard/stratboard
