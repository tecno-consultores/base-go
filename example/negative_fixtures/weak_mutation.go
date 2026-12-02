package negative

// WeakAdd has an unasserted branch so gremlins mutation testing must fail at threshold 80%.
func WeakAdd(a, b int) int {
	if a > 0 {
		return a + b
	}
	return b
}
