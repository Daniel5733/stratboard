package metrics

import "testing"

func TestParseReturns(t *testing.T) {
	got, err := ParseReturns("100, -50 25\n0;-10000", 10)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	want := []int{100, -50, 25, 0, -10000}
	if len(got) != len(want) {
		t.Fatalf("len %d, want %d", len(got), len(want))
	}
	for i := range want {
		if got[i] != want[i] {
			t.Fatalf("got[%d]=%d want %d", i, got[i], want[i])
		}
	}
	if _, err := ParseReturns("", 10); err != ErrEmpty {
		t.Fatalf("empty: got %v", err)
	}
	if _, err := ParseReturns("1,2,3", 2); err != ErrTooMany {
		t.Fatalf("too many: got %v", err)
	}
	if _, err := ParseReturns("1.5", 10); err != ErrBadNumber {
		t.Fatalf("decimal: got %v", err)
	}
	if _, err := ParseReturns("-10001", 10); err != ErrOutOfRange {
		t.Fatalf("below -100%%: got %v", err)
	}
	if _, err := ParseReturns("50001", 10); err != ErrOutOfRange {
		t.Fatalf("above +500%%: got %v", err)
	}
}

func TestCompounding(t *testing.T) {
	// +10% then -10% = -1%.
	if got := TotalReturnBP([]int{1000, -1000}); got != -100 {
		t.Fatalf("total = %d, want -100", got)
	}
	// +100% twice = +300%.
	if got := TotalReturnBP([]int{10000, 10000}); got != 30000 {
		t.Fatalf("total = %d, want 30000", got)
	}
	// A -100% period wipes the curve out and it stays at zero.
	if got := TotalReturnBP([]int{5000, -10000, 2000}); got != -10000 {
		t.Fatalf("total = %d, want -10000", got)
	}
	curve := Equity([]int{1000, -1000})
	if len(curve) != 3 || curve[0] != EquityScale || curve[1] != 1_100_000 || curve[2] != 990_000 {
		t.Fatalf("curve = %v", curve)
	}
}

func TestMaxDrawdown(t *testing.T) {
	// 1.0 -> 1.2 -> 0.9 (-25% from peak) -> 1.08.
	if got := MaxDrawdownBP([]int{2000, -2500, 2000}); got != 2500 {
		t.Fatalf("dd = %d, want 2500", got)
	}
	if got := MaxDrawdownBP([]int{100, 200, 300}); got != 0 {
		t.Fatalf("rising curve dd = %d, want 0", got)
	}
}

func TestWinRate(t *testing.T) {
	if got := WinRateBP([]int{10, -5, 0, 7}); got != 5000 {
		t.Fatalf("win rate = %d, want 5000", got)
	}
	if got := WinRateBP(nil); got != 0 {
		t.Fatalf("empty win rate = %d", got)
	}
}

func TestSharpe(t *testing.T) {
	// Mean 10 bp, sample std 20 bp (values -10, 30 alternating), 252 periods/yr:
	// sharpe = 0.5 * sqrt(252) = 7.937 -> 793.
	rets := []int{-10, 30, -10, 30}
	if got := MeanBPx100(rets); got != 1000 {
		t.Fatalf("mean x100 = %d, want 1000", got)
	}
	// sample variance = 4*400/3 = 533.33 -> std 23.09 bp -> 2309 x100.
	if got := StdBPx100(rets); got != 2309 {
		t.Fatalf("std x100 = %d, want 2309", got)
	}
	// 1000 * 1587 / 2309 = 687 (sqrt(252)=15.87; 0.4330*15.87 = 6.87).
	if got := SharpeX100(rets, 252); got != 687 {
		t.Fatalf("sharpe x100 = %d, want 687", got)
	}
	if got := SharpeX100([]int{5, 5, 5}, 365); got != 0 {
		t.Fatalf("flat sharpe = %d, want 0", got)
	}
	if got := SharpeX100([]int{5}, 365); got != 0 {
		t.Fatalf("single-period sharpe = %d, want 0", got)
	}
}

func TestISqrt(t *testing.T) {
	cases := map[int64]int64{0: 0, 1: 1, 2: 1, 15: 3, 16: 4, 2520000: 1587, 3650000: 1910}
	for n, want := range cases {
		if got := ISqrt(n); got != want {
			t.Fatalf("ISqrt(%d) = %d, want %d", n, got, want)
		}
	}
}

func TestFormat(t *testing.T) {
	cases := []struct {
		got, want string
	}{
		{FormatBP(1234), "+12.34%"},
		{FormatBP(-50), "-0.50%"},
		{FormatBP(0), "+0.00%"},
		{FormatX100(150), "1.50"},
		{FormatX100(-25), "-0.25"},
		{FormatX100(7), "0.07"},
	}
	for _, c := range cases {
		if c.got != c.want {
			t.Fatalf("got %q, want %q", c.got, c.want)
		}
	}
}
