package discount

import (
	"errors"
	"testing"

	"github.com/google/uuid"
)

func TestCalculateDiscountNominal(t *testing.T) {
	t.Parallel()

	cases := []struct {
		name    string
		amount  int
		percent int
		want    int
	}{
		{name: "nominal", amount: 200, percent: 15, want: 170},
		{name: "zero amount", amount: 0, percent: 0, want: 0},
		{name: "full discount", amount: 100, percent: 100, want: 0},
	}

	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			t.Parallel()
			got, err := CalculateDiscount(tc.amount, tc.percent)
			if err != nil {
				t.Fatalf("unexpected error: %v", err)
			}
			if got != tc.want {
				t.Fatalf("got %d, want %d", got, tc.want)
			}
		})
	}
}

func TestCalculateDiscountInvalidInputs(t *testing.T) {
	t.Parallel()

	cases := []struct {
		name    string
		amount  int
		percent int
	}{
		{name: "negative amount", amount: -1, percent: 10},
		{name: "negative percent", amount: 100, percent: -1},
		{name: "percent above max", amount: 100, percent: 101},
	}

	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			t.Parallel()
			_, err := CalculateDiscount(tc.amount, tc.percent)
			if !errors.Is(err, ErrNegativeAmount) {
				t.Fatalf("expected ErrNegativeAmount, got %v", err)
			}
		})
	}
}

func TestNewReceiptID(t *testing.T) {
	t.Parallel()
	id := NewReceiptID()
	if _, err := uuid.Parse(id); err != nil {
		t.Fatalf("expected valid UUID, got %q: %v", id, err)
	}
}
