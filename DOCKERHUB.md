# sinfallas/base-go

[![Docker Pulls](https://img.shields.io/docker/pulls/sinfallas/base-go?style=flat&logo=docker&color=blue)](https://hub.docker.com/r/sinfallas/base-go)
[![Multi-Arch](https://img.shields.io/badge/Arch-linux%2Famd64%20%7C%20linux%2Farm64-informational)](https://hub.docker.com/r/sinfallas/base-go)
[![Non-Root](https://img.shields.io/badge/User-10001%3A10001%20non--root-brightgreen)](https://hub.docker.com/r/sinfallas/base-go)
[![License: GPL-2.0-only](https://img.shields.io/badge/License-GPL--2.0--only-blue.svg)](https://github.com/tecno-consultores/base-go/blob/main/LICENSE)
[![Docs](https://img.shields.io/badge/Docs-EN%20%7C%20ES-0db7ed)](https://docs-11x.tecnoconsultores.net/qa-11x/docker-images/)

A ready-to-use, non-root, multi-architecture **Go** container image on Debian Trixie preloaded with **`golangci-lint` (v2)**, **`govulncheck`**, **`gremlins`** (mutation testing), **`gocov` / `gocov-xml` / `gcov2lcov`**, **`sqlc`**, **`goose`**, **`migrate`**, and **`cyclonedx-gomod`** — so you can lint, test, audit, and build Go services without installing any Go toolchain on your host.

**Works 100% standalone** in any local project or CI/CD pipeline. It is also used as an official execution image by the [QA-11X](https://docs-11x.tecnoconsultores.net/qa-11x/) ecosystem, though **no QA-11X setup is required**.

---

## Quick Start (Standalone Usage)

### 1. Run `go vet`, `golangci-lint`, and race-checked tests

```bash
docker run --rm \
  -u "$(id -u):$(id -g)" \
  -e HOME=/tmp \
  -e GOMODCACHE=/go/pkg/mod \
  -v "$(pwd):/workspace" \
  -v "${HOME}/.cache/gomod:/go/pkg/mod" \
  -w /workspace \
  sinfallas/base-go:latest \
  bash -euo pipefail -c "go vet ./... && golangci-lint run ./... && go test -race ./..."
```

### 2. Optional: Air-gapped offline execution (`--network none --read-only`)

Once `${HOME}/.cache/gomod` is populated (`go mod download`), run completely offline:

```bash
docker run --rm --restart=no --network none --read-only \
  --cap-drop=ALL --security-opt=no-new-privileges:true \
  --tmpfs /tmp:rw,exec,nosuid,nodev \
  -u "$(id -u):$(id -g)" \
  -e HOME=/tmp \
  -e GOMODCACHE=/go/pkg/mod \
  -e GOCACHE=/tmp/go-build \
  -e GOLANGCI_LINT_CACHE=/tmp/golangci-cache \
  -v "$(pwd):/workspace" \
  -v "${HOME}/.cache/gomod:/go/pkg/mod:ro" \
  -w /workspace \
  sinfallas/base-go:latest \
  bash -euo pipefail -c "go vet -mod=readonly ./... && golangci-lint run --modules-download-mode=readonly ./... && go test -mod=readonly -race ./..."
```

---

## Supported Tags & Architectures

| Tag | Go Toolchain / Base OS | Architectures | Channel |
| :--- | :--- | :--- | :--- |
| `latest`, `1.27` | Go `1.27` (`golang:1.27-trixie`) | `linux/amd64`, `linux/arm64` | Current default |
| `1.26` | Go `1.26` (`golang:1.26-trixie`) | `linux/amd64`, `linux/arm64` | Active maintenance branch |

---

## What's Included

- **Toolchain:** Go `1.26` / `1.27`, `go vet`, CGO/race detector support.
- **Linting & Static Security:** `golangci-lint` (v2), `govulncheck`.
- **Coverage & Mutation Testing:** `gocov`, `gocov-xml` (Cobertura XML), `gcov2lcov` (LCOV), `gremlins` (`v0.10.2`).
- **Database & Supply Chain:** `sqlc`, `goose`, `migrate` (PostgreSQL), `cyclonedx-gomod` (SBOM).
- **Container Defaults:** `USER 10001:10001` (`appuser`), `WORKDIR /workspace`, `HOME=/tmp`, `GOTOOLCHAIN=local`, compatible with arbitrary `-u "$(id -u):$(id -g)"` and read-only caches.

---

## Documentation, Source & Support

- **Full Standalone Guide, CI/CD & Mutation Recipes:** [English](https://docs-11x.tecnoconsultores.net/qa-11x/docker-images/) · [Español](https://docs-11x.tecnoconsultores.net/es/qa-11x/docker-images/)
- **Docker Troubleshooting (UID/GID, caches & read-only tips):** [docs-11x.tecnoconsultores.net/qa-11x/docker-troubleshooting/](https://docs-11x.tecnoconsultores.net/qa-11x/docker-troubleshooting/)
- **Source Code, Dockerfile & Local Build Guide:** [github.com/tecno-consultores/base-go](https://github.com/tecno-consultores/base-go)
- **License:** [GPL-2.0-only](https://github.com/tecno-consultores/base-go/blob/main/LICENSE) — Copyright (C) 2026 Jesus Palencia (Tecno Consultores)
