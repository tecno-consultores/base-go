package negative

import (
	"fmt"
	"os/exec"
)

// BadShell triggers gosec G204 and errcheck failures intentionally (must fail golangci-lint).
func BadShell(userInput string) {
	cmd := exec.Command("sh", "-c", userInput)
	cmd.Run()
	fmt.Println(userInput)
}
