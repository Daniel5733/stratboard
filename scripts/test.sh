#!/usr/bin/env bash
# Runs the Gno tests inside the official examples workspace (gno-mainnet clone),
# which already has every gno.land/p/nt dependency locally. Works around gno on
# Windows failing to download dependencies (backslashes in package paths).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GNO_SRC="${GNO_SRC:-$HOME/src/gno-mainnet}"
EX="$GNO_SRC/examples/gno.land"
rm -rf "$EX/p/stratboard" "$EX/r/stratboard"
mkdir -p "$EX/p/stratboard" "$EX/r/stratboard"
cp -r "$ROOT/gno/p/metrics" "$EX/p/stratboard/metrics"
cp -r "$ROOT/gno/r/stratboard" "$EX/r/stratboard/stratboard"
cd "$GNO_SRC/examples"
status=0
gno test -v ./gno.land/p/stratboard/metrics/ ./gno.land/r/stratboard/stratboard/ || status=$?
rm -rf "$EX/p/stratboard" "$EX/r/stratboard"
exit $status
