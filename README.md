# sinfallas/base-go

**Non-Root Ephemeral Go QA & DevSecOps Docker Image for [`QA-11X`](https://github.com/tecno-consultores/qa-11x) (`Rule Zero` Compliant).**

[![License: GPL v2](https://img.shields.io/badge/License-GPL--2.0--only-blue.svg)](https://github.com/tecno-consultores/base-go/blob/main/LICENSE)
[![Docker Pulls](https://img.shields.io/docker/pulls/sinfallas/base-go)](https://hub.docker.com/r/sinfallas/base-go)
[![Rule Zero: Ephemeral Docker](https://img.shields.io/badge/Rule%20Zero-Non--Root%20%7C%20Offline--Ready-0db7ed)](https://github.com/tecno-consultores/qa-11x)
[![Multi-Arch](https://img.shields.io/badge/Arch-linux%2Famd64%20%7C%20linux%2Farm64-informational)](https://hub.docker.com/r/sinfallas/base-go)
[![Trivy Scan](https://img.shields.io/badge/Trivy-HIGH%2FCRITICAL%20%3D%200-brightgreen)](https://github.com/tecno-consultores/base-go)

`sinfallas/base-go` is the official zero-host-contamination Go execution environment for the **QA-11X** standard. It bundles the Go toolchain with strict SAST/complexity linting, race-detector unit testing, Cobertura XML / LCOV coverage normalization, mutation testing, database migration & SQL compilation parity, and CycloneDX SBOM generation—engineered to run deterministically under arbitrary non-root UIDs (`-u "$(id -u):$(id -g)"`) and air-gapped networks (`--network none`).

---

## 📦 Pre-Baked Tooling Matrix

| Layer (QA-11X Pyramid) | Tool / Component | Purpose in `FULL_11X` / `standard` |
| :--- | :--- | :--- |
| **Toolchain & Compiler** | `go` (`1.26`, `1.27`), `go vet` | Ultra-fast compilation, race detection (`-race`), and hermetic `-mod=readonly` / `-mod=vendor` builds |
| **L1–L2: SAST & Complexity** | `golangci-lint` (v2) | Enforces `gosec` (SAST), `gocyclo` (`<= 5`), `gocognit` (`<= 15`), `errcheck`, and strict formatting |
| **L3: Coverage (`>= 95%`)** | `gocov` + `gocov-xml` / `gcov2lcov` | Converts native `go test -coverprofile` profiles into `cobertura.xml` and `lcov.info` for differential gates |
| **L4: DB Parity (Optional)** | `goose`, `migrate` (`postgres`), `sqlc` | Offline SQL type-safety (`sqlc compile`) & PostgreSQL 17 RLS migration verification |
| **L5: SCA & Supply Chain** | `cyclonedx-gomod`, `govulncheck` | Deterministic Go module dependency graph & CycloneDX SBOM generation |
| **L8: Mutation (`MSI >= 80%`)** | `gremlins` (`v0.10.2`) | Fast mutation testing (`gremlins unleash`) unified across Go 1.26 and 1.27 |

---

## 🏷️ Supported Tags & Architectures

Built for **`linux/amd64`** and **`linux/arm64`** with continuous vulnerability gating (`Trivy HIGH/CRITICAL = 0`) from a single parameterized `Dockerfile` orchestrated by `docker-bake.hcl`:

| Tag | Go Toolchain / Base OS | Architectures | Notes / Channel |
| :--- | :--- | :--- | :--- |
| `latest`, `1.27` | Go `1.27` (`golang:1.27-trixie`) | `linux/amd64`, `linux/arm64` | Current QA-11X default + unified `gremlins v0.10.2` |
| `1.26` | Go `1.26` (`golang:1.26-trixie`) | `linux/amd64`, `linux/arm64` | Active maintenance branch + unified `gremlins v0.10.2` |

---

## ⚡ Quickstart (`Rule Zero` Ephemeral Execution)

Nothing is installed on your workstation. Mount your workspace, map your host UID/GID so build artifacts never pollute permissions, and run hermetically:

### 1. Pre-Download Go Modules (Online Warm-Up)

Populate a local module cache (or vendor directory) once before switching to `--network none`:

```bash
docker run --rm --restart=no \
  -u "$(id -u):$(id -g)" \
  -e HOME=/tmp \
  -e GOMODCACHE=/go/pkg/mod \
  -v "$(pwd):/workspace" \
  -v "${HOME}/.cache/qa-11x-gomod:/go/pkg/mod" \
  -w /workspace \
  sinfallas/base-go:latest \
  go mod download
```

### 2. Air-Gapped SAST, Vet & Complexity Lint (`--network none`)

```bash
docker run --rm --restart=no --network none --read-only \
  --tmpfs /tmp:rw,exec,nosuid,nodev \
  -u "$(id -u):$(id -g)" \
  -e HOME=/tmp \
  -e GOMODCACHE=/go/pkg/mod \
  -e GOCACHE=/tmp/go-build \
  -e GOLANGCI_LINT_CACHE=/tmp/golangci-cache \
  -v "$(pwd):/workspace:ro" \
  -v "${HOME}/.cache/qa-11x-gomod:/go/pkg/mod:ro" \
  -w /workspace \
  sinfallas/base-go:latest \
  sh -c "go vet -mod=readonly ./... && golangci-lint run --modules-download-mode=readonly ./..."
```

### 3. Race-Checked Unit Tests & Coverage Normalization (`>= 95%` Gate)

```bash
docker run --rm --restart=no --network none --read-only \
  --tmpfs /tmp:rw,exec,nosuid,nodev \
  -u "$(id -u):$(id -g)" \
  -e HOME=/tmp \
  -e GOMODCACHE=/go/pkg/mod \
  -e GOCACHE=/tmp/go-build \
  -v "$(pwd):/workspace" \
  -v "${HOME}/.cache/qa-11x-gomod:/go/pkg/mod:ro" \
  -w /workspace \
  sinfallas/base-go:latest \
  sh -c "go test -mod=readonly -race -covermode=atomic -coverprofile=coverage.out ./... && gocov convert coverage.out | gocov-xml > coverage.cobertura.xml && gcov2lcov -infile=coverage.out -outfile=lcov.info"
```

### 4. Mutation Testing (`gremlins`)

Verify test suite effectiveness (`MSI >= 80%`) completely offline:

```bash
docker run --rm --restart=no --network none --read-only \
  --tmpfs /tmp:rw,exec,nosuid,nodev \
  -u "$(id -u):$(id -g)" \
  -e HOME=/tmp \
  -e GOMODCACHE=/go/pkg/mod \
  -e GOCACHE=/tmp/go-build \
  -v "$(pwd):/workspace:ro" \
  -v "${HOME}/.cache/qa-11x-gomod:/go/pkg/mod:ro" \
  -w /workspace \
  sinfallas/base-go:latest \
  gremlins unleash --threshold-efficacy 80 .
```

### 5. Supply-Chain Audit & CycloneDX SBOM

```bash
docker run --rm --restart=no --network none --read-only \
  --tmpfs /tmp:rw,exec,nosuid,nodev \
  -u "$(id -u):$(id -g)" \
  -e HOME=/tmp \
  -e GOMODCACHE=/go/pkg/mod \
  -e GOCACHE=/tmp/go-build \
  -v "$(pwd):/workspace" \
  -v "${HOME}/.cache/qa-11x-gomod:/go/pkg/mod:ro" \
  -w /workspace \
  sinfallas/base-go:latest \
  cyclonedx-gomod mod -licenses -json -output bom.json
```

---

## 🔧 Critical Environment Variables for Offline & Non-Root Mode

To guarantee smooth execution under `-u "$(id -u):$(id -g)"` with `--network none --read-only` and read-only caches, the image standardizes the following paths:

| Variable | Recommended Value | Rationale |
| :--- | :--- | :--- |
| `HOME` | `/tmp` | Prevents permission errors for Go sub-tools writing config/telemetry metadata under arbitrary host UIDs. |
| `GOMODCACHE` | `/go/pkg/mod` | Decouples module cache so pre-fetched dependencies can be mounted `:ro` with `-mod=readonly` (or skipped via `-mod=vendor`). |
| `GOCACHE` | `/tmp/go-build` | Directs ephemeral compiler build cache to writable `/tmp` inside non-root containers. |
| `GOLANGCI_LINT_CACHE` | `/tmp/golangci-cache` | Prevents `golangci-lint` cache permission failures when running with host UIDs. |
| `GOTOOLCHAIN` | `local` | Guarantees hermetic builds without automatic toolchain downloads. |

---

## 🛡️ Security & Rule Zero Guarantees

* **Zero Host Pollution:** No local Go SDK, Cgo toolchains, or global `$GOPATH/bin` binaries installed on developer machines.
* **Non-Root by Design:** Default `UID 10001:10001` (`appuser`) and world-readable `/usr/local/go` + `/usr/local/bin` binaries run seamlessly under any unprivileged UID/GID.
* **STIG / OWASP SAST Ready:** Pre-configured compatibility with `gosec` and QA-11X static checks auditing `os/exec.Command`, unsafe `text/template` HTML rendering, and SQL concatenation sinks.
* **Zero High/Critical CVEs:** Continuously scanned with Aqua Trivy (`0.76.2`, `HIGH,CRITICAL = 0` blocking gate before image publication).

---

## 🛠️ Local Build, `docker-bake.hcl` & Trivy Certification

The embedded `example/` module includes a real pinned dependency (`github.com/google/uuid`) to exercise `-mod=readonly`, read-only `GOMODCACHE`, CycloneDX license detection, and negative fixtures for `golangci-lint` and `gremlins`:

```bash
# Preview resolved Bake plan and audit Dockerfile IaC
./build.sh --print
./build.sh --check

# Build, run offline/read-only positive + negative validation and Trivy gate locally without pushing
./build.sh --local
./build.sh --local 1.27

# Verify linux/arm64 execution explicitly
./build.sh --arm64-check

# Certify zero HIGH/CRITICAL vulnerabilities (Rule Zero gate)
docker run --rm --restart=no \
  -v /var/run/docker.sock:/var/run/docker.sock:ro \
  -v qa11x_trivy_cache:/root/.cache/trivy \
  aquasec/trivy:0.76.2@sha256:8f6bb947dbc528902e11f2f5be52f7b519f6a39d5d148f41166f2040499768fb image \
  --severity HIGH,CRITICAL \
  --ignore-unfixed \
  --exit-code 1 \
  sinfallas/base-go:latest
```

---

## 📄 Source Code, Author, Copyright & License

* **GitHub Repository:** [https://github.com/tecno-consultores/base-go](https://github.com/tecno-consultores/base-go)
* **Docker Hub:** [https://hub.docker.com/r/sinfallas/base-go](https://hub.docker.com/r/sinfallas/base-go)
* **Author:** Jesus Palencia (`<sinfallas@gmail.com>`)
* **Copyright:** `Copyright (C) 2026 Jesus Palencia <sinfallas@gmail.com> (Creado en Tecno Consultores)`
* **License:** Distributed under the [GNU General Public License v2.0 only (`GPL-2.0-only`)](https://github.com/tecno-consultores/base-go/blob/main/LICENSE).
