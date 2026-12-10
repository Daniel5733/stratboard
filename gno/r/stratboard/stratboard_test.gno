package stratboard

import (
	"strings"
	"testing"

	"gno.land/p/nt/testutils/v0"
	"gno.land/p/nt/uassert/v0"
)

var (
	alice = testutils.TestAddress("alice")
	bob   = testutils.TestAddress("bob")
)

func TestPublishAppendEndorse(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	id := Publish(cross(cur), "SOL trend 20/50", "SOL/USDC", 365, "100,-50,200,-25,80,40", "sha256:abc", "MA crossover, daily closes")
	uassert.Equal(t, 1, Count())

	st := GetStats(id)
	uassert.Equal(t, 6, st.BacktestPeriods)
	uassert.Equal(t, 0, st.LivePeriods)
	uassert.True(t, st.BacktestSharpe > 0)

	n := AppendLive(cross(cur), id, "-30, 10, -20")
	uassert.Equal(t, 3, n)
	st = GetStats(id)
	uassert.Equal(t, 3, st.LivePeriods)
	uassert.True(t, st.LiveSharpe < st.BacktestSharpe)

	// Someone else cannot append to alice's record.
	testing.SetRealm(testing.NewUserRealm(bob))
	uassert.AbortsWithMessage(t, cur, "only the author can append live returns", func() {
		AppendLive(cross(cur), id, "500")
	})

	// Bob can endorse once.
	uassert.Equal(t, 1, Endorse(cross(cur), id))
	uassert.AbortsWithMessage(t, cur, "already endorsed", func() {
		Endorse(cross(cur), id)
	})

	// Alice cannot endorse her own strategy.
	testing.SetRealm(testing.NewUserRealm(alice))
	uassert.AbortsWithMessage(t, cur, "you cannot endorse your own strategy", func() {
		Endorse(cross(cur), id)
	})
}

func TestPublishValidation(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	uassert.AbortsWithMessage(t, cur, "name is required and must be at most 64 characters", func() {
		Publish(cross(cur), "  ", "X", 365, "1,2", "", "")
	})
	uassert.AbortsWithMessage(t, cur, "periodsPerYear must be between 1 and 8760", func() {
		Publish(cross(cur), "x", "X", 0, "1,2", "", "")
	})
	uassert.AbortsWithMessage(t, cur, "a backtest needs at least 2 periods", func() {
		Publish(cross(cur), "x", "X", 365, "1", "", "")
	})
	uassert.AbortsWithMessage(t, cur, "a return is outside -10000..50000 bp", func() {
		Publish(cross(cur), "x", "X", 365, "1,-20000", "", "")
	})
	uassert.PanicsWithMessage(t, cur, "strategy not found: nope", func() {
		GetStats("nope")
	})
}

func TestRender(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	id := Publish(cross(cur), "Dip | buyer [x]", "BONK/SOL", 365, "300,-100,250,-50", "", "buys RSI<30")
	AppendLive(cross(cur), id, "-200,50")

	home := Render("")
	uassert.True(t, strings.Contains(home, "# Stratboard"))
	// The pipe and brackets are neutralised so the table stays intact.
	uassert.True(t, strings.Contains(home, "Dip / buyer (x)"))
	uassert.True(t, strings.Contains(home, "Sort by:"))

	detail := Render("s/" + id)
	uassert.True(t, strings.Contains(detail, "data:image/svg+xml;base64,"))
	uassert.True(t, strings.Contains(detail, "**Verdict:**"))
	uassert.True(t, strings.Contains(detail, "| Periods | 4 | 2 |"))

	author := Render("a/" + alice.String())
	uassert.True(t, strings.Contains(author, "Dip / buyer (x)"))

	uassert.True(t, strings.Contains(Render("s/missing"), "# Not found"))
	uassert.True(t, strings.Contains(Render("?sort=backtest"), "**backtest Sharpe**"))
}

func TestVerdict(t *testing.T) {
	flat := []int{0, 0, 0, 0}
	st := Stats{BacktestSharpe: 80, LivePeriods: 4}
	uassert.True(t, strings.Contains(verdict(st, flat), "too early. The strategy has been out of the market for all 4 live periods"))

	few := []int{10, -5, 0, 20}
	st = Stats{BacktestSharpe: 100, LiveSharpe: 10, LivePeriods: 4}
	uassert.True(t, strings.Contains(verdict(st, few), "too early. 4 of the 30 live periods"))

	many := make([]int, 30)
	many[3] = 15
	st = Stats{BacktestSharpe: 100, LiveSharpe: 10, LivePeriods: 30}
	uassert.True(t, strings.Contains(verdict(st, many), "likely overfit"))
	st.LiveSharpe = 50
	uassert.True(t, strings.Contains(verdict(st, many), "fading. Live Sharpe keeps 50%"))
	st.LiveSharpe = 90
	uassert.True(t, strings.Contains(verdict(st, many), "holding up"))

	st = Stats{BacktestSharpe: -20, LivePeriods: 4}
	uassert.True(t, strings.Contains(verdict(st, flat), "backtest itself was not profitable"))
}
