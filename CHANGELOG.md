# Changelog

All notable changes to `sinfallas/base-go` are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.1.0] - 2026-12-31

### Added
- Added standalone Docker Hub overview (`DOCKERHUB.md`).

### Security
- Rebuilt multi-architecture matrix (`1.26`, `1.27`, `latest`) with updated Debian Trixie security packages (`linux-libc-dev >= 6.12.123-1`, resolving 48 `HIGH`/`CRITICAL` kernel header CVEs).

### Changed
- Bumped `gremlins` `v0.9.2` → `v0.10.2`, `sqlc` `v1.31.1` → `v1.32.0`, and `govulncheck` `v1.10.0` → `v1.11.0` in `Dockerfile` and `README.md`.

## [2026-12-18]

### Security
- Built `goose` (`v3.30.2`) via `build_patched_go_tool` with `golang.org/x/net@v0.65.0` to resolve `CVE-2026-97044` and `CVE-2026-97047`.

### Changed
- Bumped `golangci-lint` `v2.15.0` → `v2.16.0` and `gremlins` `v0.7.0` → `v0.9.2` in `Dockerfile` and `README.md`.
- Bumped patched Go transitive security modules: `golang.org/x/tools` (`v0.54.0`), `golang.org/x/crypto` (`v0.62.0`), `golang.org/x/net` (`v0.65.0`), `golang.org/x/text` (`v0.45.0`), and `google.golang.org/grpc` (`v1.86.0`).
- Restored executable mode (`+x`) on `build.sh`.
- Migrated legacy `changelog` to Keep a Changelog format (`CHANGELOG.md`).

## [2026-12-02]

### Changed
- Unified `Dockerfile-1.26` and `Dockerfile-1.27` into a single parameterized `Dockerfile` + `docker-bake.hcl` matrix (`1.26`, `1.27`, `latest`).

### Added
- Added unified `gremlins` mutation testing, negative `golangci-lint` and `gremlins` fixtures, and `linux/arm64` validation.

## [2026-12-01]

### Added
- Initial hardened non-root (`10001:10001`) Go `1.26`/`1.27` QA-11X v3.0 images with `golangci-lint v2`, `gocov`, `gocov-xml`, `gcov2lcov`, `gremlins`, `cyclonedx-gomod`, `govulncheck`, `goose`, `migrate` (`postgres`), and `sqlc`.
- Added `build.sh` with `--local` mode, air-gapped read-only smoke test over `example/`, and Trivy `0.76.2` (`HIGH,CRITICAL = 0`) gate.
