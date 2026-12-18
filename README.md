# Stratboard

**A public track record for trading strategies on gno.land: publish your backtest, then let live results prove it.**

Anyone can show a backtest with a Sharpe of 3. Most of them are overfit: tuned on the same data they are judged on, and they fall apart once real trading starts. A backtest posted on a website or in a tweet can also be edited later, or quietly deleted.

Stratboard fixes the order of events on-chain:

1. You **publish** a strategy with its backtest returns. They are frozen at that block.
2. From then on you can only **append live returns**. Each batch is stamped with the block height, and nothing already stored can be changed or removed.
3. The board shows **backtest Sharpe vs live Sharpe** side by side. The **gap** column tells you how much of the backtest survived contact with the market.

Every page is rendered by the realm itself in gnoweb: a sortable leaderboard, and for each strategy an SVG equity curve (grey = backtest, green = live), a metrics table and a verdict ("holding up", "fading", "likely overfit"; "too early" until 30 live periods, or while the strategy has stayed out of the market).

> Built for the [Gnome Tavern hackathon](https://dorahacks.io/hackathon/gnome-tavern/detail) on DoraHacks.

- **Live on Gno.land mainnet (`gnoland-1`):** [gno.land/r/g10w3xps42kwrzuygz4uy4qewhp0sqlwyd7d6t26/stratboard](https://gno.land/r/g10w3xps42kwrzuygz4uy4qewhp0sqlwyd7d6t26/stratboard), metrics package at [gno.land/p/g10w3xps42kwrzuygz4uy4qewhp0sqlwyd7d6t26/metrics](https://gno.land/p/g10w3xps42kwrzuygz4uy4qewhp0sqlwyd7d6t26/metrics). Deployed 2026-12-16 with the same key and the same five strategies; the live days since each backtest ended were added in one batch right after the deploy, then daily.
- **Testnet (Onyx, `onyx-1`), with the full day-by-day record:** [gno.land/r/g10w3xps42kwrzuygz4uy4qewhp0sqlwyd7d6t26/stratboard2](https://onyx.testnets.gno.land/r/g10w3xps42kwrzuygz4uy4qewhp0sqlwyd7d6t26/stratboard2), metrics package at [gno.land/p/g10w3xps42kwrzuygz4uy4qewhp0sqlwyd7d6t26/metrics](https://onyx.testnets.gno.land/p/g10w3xps42kwrzuygz4uy4qewhp0sqlwyd7d6t26/metrics)
- **First deployment (2026-12-05):** [gno.land/r/g10w3xps42kwrzuygz4uy4qewhp0sqlwyd7d6t26/stratboard](https://onyx.testnets.gno.land/r/g10w3xps42kwrzuygz4uy4qewhp0sqlwyd7d6t26/stratboard) still holds the same four strategies with one live batch per day. It labelled a strategy that sat out of the market for a few days as "likely overfit"; a published realm cannot be changed, so the fixed realm went to `stratboard2` (2026-12-10), with the same backtests and the live days since 2026-12-05 appended in one batch.
- **Strategy 5 (2026-12-11):** while the first four sat out of a falling market, a PYTH dip buyer was published with a backtest ending the day before (2025-12-11 to 2026-12-10). Its live record starts on 2026-12-11; days already known at publication were never added as live.
- **Demo video:** https://youtu.be/OVKl0wX_kz4 (recorded on mainnet, 2026-12-16)
- **Hackathon entry:** submitted 2026-12-14. Submissions closed 2026-12-18 01:00 UTC, with live returns on mainnet through 2026-12-16. Days appended after that are outside the judged entry.

![Stratboard leaderboard](docs/screenshots/board.png)
![Strategy page with equity curve](docs/screenshots/strategy.png)

## What is on-chain

| Path | What it is |
| --- | --- |
| `gno.land/p/<namespace>/metrics` | Pure package: performance metrics with integer math only, so every node computes identical numbers |
| `gno.land/r/<namespace>/stratboard` | The realm: strategies, live records, endorsements, and the gnoweb pages |

### Realm functions

| Function | Who | What it does |
| --- | --- | --- |
| `Publish(name, market, periodsPerYear, backtestReturns, dataHash, notes) string` | anyone | Records a strategy and returns its id. Returns are basis points per period, comma separated (`125` = +1.25%, `-300` = −3%). |
| `AppendLive(id, liveReturns) int` | author only | Appends live returns (up to 366 per call), stamped with the current block height. Returns the live record length. |
| `Endorse(id) int` | anyone but the author | One endorsement per address. Returns the endorsement count. |
| `GetStats(id) Stats` | read-only | Backtest and live periods, total return, Sharpe, max drawdown, endorsements. Other realms can build on it. |
| `Count() int` | read-only | Number of published strategies. |
| `Render(path)` | gnoweb | `""` leaderboard (`?sort=live\|backtest\|endorsed\|recent`), `s/{id}` strategy page, `a/{address}` author page |

`periodsPerYear` sets how Sharpe is annualised: `365` for daily crypto, `252` for daily stocks, `52` for weekly, `12` for monthly. `dataHash` is optional; use it to commit to the exact price data the backtest used (for example its sha256), so others can rerun it.

Limits: names up to 64 characters, notes up to 600, at most 2,000 backtest periods and 2,000 live periods, single-period returns between −100% and +500%.

### Metrics (package `metrics`)

All values are integers: returns in basis points, Sharpe ×100.

- **Total return:** compounded, not summed (+10% then −10% = −1%).
- **Max drawdown:** deepest fall of the equity curve from a previous high.
- **Sharpe:** mean / sample standard deviation × √periodsPerYear, risk-free rate 0, integer square root.
- **Win rate:** share of periods with a positive return.

The equity curve uses fixed-point arithmetic with overflow guards, so a −100% period wipes the curve to zero and a runaway curve is capped instead of wrapping around.

## Use it

In gnoweb, open the realm and use the **Publish a strategy** link, or the *Actions* tab, which builds the transaction for your wallet (Adena).

From the command line with `gnokey` (mainnet below; to try it for free on the testnet, use `REALM=gno.land/r/g10w3xps42kwrzuygz4uy4qewhp0sqlwyd7d6t26/stratboard2`, `RPC=https://rpc.latest.testnets.gno.land:443` and `-chainid onyx-1`):

```sh
REALM=gno.land/r/g10w3xps42kwrzuygz4uy4qewhp0sqlwyd7d6t26/stratboard
RPC=https://rpc.gno.land:443

# Publish: 5 daily returns in basis points
gnokey maketx call -pkgpath $REALM -func Publish \
  -args "SOL trend 20/50" -args "SOL/USDC" -args 365 \
  -args "120,-40,85,-210,60" -args "sha256:<hash of your price data>" -args "Long when MA20 > MA50" \
  -gas-fee 1000000ugnot -gas-wanted 50000000 -broadcast -chainid gnoland-1 -remote $RPC mykey

# A week later: append what actually happened
gnokey maketx call -pkgpath $REALM -func AppendLive -args 1 -args "-30,15,40,-5,10,22,-18" \
  -gas-fee 1000000ugnot -gas-wanted 20000000 -broadcast -chainid gnoland-1 -remote $RPC mykey
```

## Develop

Requirements: Go and the gno toolchain (`gno`, `gnodev`, `gnokey`) built from the `chain/mainnet` branch of [gnolang/gno](https://github.com/gnolang/gno), which is the code the testnet (Onyx, `onyx-1`) runs.

```sh
git clone --depth 1 --branch chain/mainnet https://github.com/gnolang/gno.git ~/src/gno-mainnet
cd ~/src/gno-mainnet
go install ./gnovm/cmd/gno ./gno.land/cmd/gnokey
(cd contribs/gnodev && go install .)
```

| Command | What it does |
| --- | --- |
| `bash scripts/test.sh` | Runs all tests (metrics package and realm) |
| `bash scripts/dev.sh` | Starts gnodev; the board is at http://localhost:8888/r/stratboard/stratboard |
| `bash scripts/seed-local.sh` | Fills the local node with demo strategies (synthetic returns, labelled as such) |
| `node scripts/set-namespace.mjs <g1address>` | Writes `dist/<address>/` with package paths set to your namespace, ready to deploy |

The scripts run the packages inside the gno repository's `examples` workspace, where every `gno.land/p/nt/...` dependency is already present. This also works around `gno` on Windows failing to download dependencies (backslashes in package paths). Set `GNO_SRC` if your clone lives somewhere other than `~/src/gno-mainnet`.

Locally the packages use the placeholder namespace `stratboard` (`gno.land/r/stratboard/stratboard`). On a shared network you deploy under your own address namespace.

### Deploy to the testnet

```sh
node scripts/set-namespace.mjs g1...            # your gnokey address
cd dist/g1...
RPC=https://rpc.latest.testnets.gno.land:443
gnokey maketx addpkg -pkgpath gno.land/p/g1.../metrics -pkgdir p/metrics \
  -gas-fee 10000000ugnot -gas-wanted 50000000 -broadcast -chainid onyx-1 -remote $RPC mykey
gnokey maketx addpkg -pkgpath gno.land/r/g1.../stratboard -pkgdir r/stratboard \
  -gas-fee 10000000ugnot -gas-wanted 100000000 -broadcast -chainid onyx-1 -remote $RPC mykey
```

Get testnet tokens first at [faucet.gno.land](https://faucet.gno.land).

### Deploy to mainnet

`bash scripts/deploy-mainnet.sh` deploys the package and the realm to `gnoland-1` with the same key, then publishes the five strategies. It checks the balance first (about 18 GNOT: ~15 locked as storage deposit, plus gas) and asks for confirmation, because mainnet paths are permanent. Each step is skipped if already done, so a failed run can be repeated. `APPEND_LIVE=1` also appends the live days since each backtest ended. The daily append on mainnet uses its own state file:

```sh
STATE=live-state-mainnet.json REALM=gno.land/r/<addr>/stratboard REMOTE=https://rpc.gno.land:443 CHAINID=gnoland-1 bash scripts/append-live.sh
```

`OFFLINE=1` appends from the cached `data/live.json` instead of fetching prices again, for networks whose TLS inspection breaks the CoinGecko request. The cache only holds the days fetched last time, so refresh it first on a network where the request works (`node --env-file=<.env with the CoinGecko key> scripts/real-strategies.mjs --live`); otherwise the script reports nothing new to append.

## Layout

```
gno/
  p/metrics/        integer performance metrics + tests
  r/stratboard/     realm: storage and functions (stratboard.gno), gnoweb pages (render.gno), tests
scripts/            test, local node, demo data, namespace rewrite
```

## Why it matters

Backtests are cheap and easy to fake by accident. Look-ahead bias, survivorship bias (testing only on tokens that are still alive) and parameter tuning all inflate them. A live record that cannot be backfilled is the honest check. Stratboard keeps that record on-chain and puts the comparison front and centre, so the strategies that hold up are the ones that rise to the top.

## License

MIT, see [LICENSE](LICENSE).
