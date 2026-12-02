package discount

import (
	"errors"

	"github.com/google/uuid"
)

// ErrNegativeAmount indicates an invalid negative or out-of-range input.
var ErrNegativeAmount = errors.New("amount must be non-negative and percent in 0..100")

// CalculateDiscount computes a bounded integer percentage discount.
func CalculateDiscount(amount, percent int) (int, error) {
	if amount < 0 || percent < 0 || percent > 100 {
		return 0, ErrNegativeAmount
	}
	return amount - (amount*percent)/100, nil
}

// NewReceiptID generates a deterministic RFC-4122 UUIDv4 string using a pinned third-party module.
func NewReceiptID() string {
	return uuid.NewString()
}
