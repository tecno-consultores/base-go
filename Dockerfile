# SPDX-License-Identifier: GPL-2.0-only
# Copyright (C) 2026 Jesus Palencia <sinfallas@gmail.com> (Creado en Tecno Consultores)

ARG GO_VERSION=1.27
ARG TOOLS_GO_VERSION=1.27

FROM --platform=$BUILDPLATFORM golang:${TOOLS_GO_VERSION}-trixie AS tools-builder

SHELL ["/bin/bash", "-euo", "pipefail", "-c"]

ARG TARGETOS
ARG TARGETARCH

ARG GOLANGCI_LINT_VERSION="v2.16.0"
ARG GOCOV_VERSION="v1.2.1"
ARG GOCOV_XML_VERSION="v1.2.0"
ARG GCOV2LCOV_VERSION="v1.1.1"
ARG GREMLINS_VERSION="v0.10.2"
ARG CYCLONEDX_GOMOD_VERSION="v1.12.0"
ARG GOVULNCHECK_VERSION="v1.11.0"
ARG GOOSE_VERSION="v3.30.2"
ARG MIGRATE_VERSION="v4.20.1"
ARG SQLC_VERSION="v1.32.0"

ARG X_TOOLS_PATCH="v0.54.0"
ARG X_CRYPTO_PATCH="v0.62.0"
ARG X_NET_PATCH="v0.65.0"
ARG X_TEXT_PATCH="v0.45.0"
ARG GRPC_PATCH="v1.86.0"

ENV GOTOOLCHAIN="local" \
    CGO_ENABLED="0" \
    GOPATH="/tmp/gopath" \
    GOCACHE="/tmp/go-build"

RUN target_os="${TARGETOS:-linux}" \
    && target_arch="${TARGETARCH:-amd64}" \
    && mkdir -p /out /tmp/gopath /tmp/go-build /tmp/src \
    && install_go_tool() { \
         local pkg="$1"; \
         shift || true; \
         rm -rf /tmp/gopath/bin; \
         GOOS="${target_os}" GOARCH="${target_arch}" \
           go install -trimpath -ldflags="-s -w" "$@" "${pkg}" || return 1; \
         find /tmp/gopath/bin -maxdepth 2 -type f -executable -exec cp -f {} /out/ \; || return 1; \
       } \
    && build_patched_go_tool() { \
         local repo="$1" tag="$2" cmd_pkg="$3" out_bin="$4"; \
         shift 4; \
         local dir="/tmp/src/${out_bin}"; \
         rm -rf "${dir}"; \
         git clone --depth 1 --branch "${tag}" "${repo}" "${dir}" || return 1; \
         (cd "${dir}" \
           && go get "$@" \
           && go mod tidy \
           && GOOS="${target_os}" GOARCH="${target_arch}" \
              go build -trimpath -ldflags="-s -w" -o "/out/${out_bin}" "${cmd_pkg}") || return 1; \
         rm -rf "${dir}"; \
       } \
    && install_go_tool "github.com/golangci/golangci-lint/v2/cmd/golangci-lint@${GOLANGCI_LINT_VERSION}" \
    && build_patched_go_tool "https://github.com/axw/gocov.git" "${GOCOV_VERSION}" "./gocov" "gocov" \
         "golang.org/x/tools@${X_TOOLS_PATCH}" \
    && install_go_tool "github.com/AlekSi/gocov-xml@${GOCOV_XML_VERSION}" \
    && install_go_tool "github.com/jandelgado/gcov2lcov@${GCOV2LCOV_VERSION}" \
    && build_patched_go_tool "https://github.com/go-gremlins/gremlins.git" "${GREMLINS_VERSION}" "./cmd/gremlins" "gremlins" \
         "golang.org/x/text@${X_TEXT_PATCH}" \
    && build_patched_go_tool "https://github.com/CycloneDX/cyclonedx-gomod.git" "${CYCLONEDX_GOMOD_VERSION}" "./cmd/cyclonedx-gomod" "cyclonedx-gomod" \
         "golang.org/x/crypto@${X_CRYPTO_PATCH}" "golang.org/x/net@${X_NET_PATCH}" "golang.org/x/text@${X_TEXT_PATCH}" \
    && install_go_tool "golang.org/x/vuln/cmd/govulncheck@${GOVULNCHECK_VERSION}" \
    && build_patched_go_tool "https://github.com/pressly/goose.git" "${GOOSE_VERSION}" "./cmd/goose" "goose" \
         "golang.org/x/net@${X_NET_PATCH}" \
    && install_go_tool "github.com/golang-migrate/migrate/v4/cmd/migrate@${MIGRATE_VERSION}" -tags postgres \
    && build_patched_go_tool "https://github.com/sqlc-dev/sqlc.git" "${SQLC_VERSION}" "./cmd/sqlc" "sqlc" \
         "golang.org/x/net@${X_NET_PATCH}" "golang.org/x/text@${X_TEXT_PATCH}" "google.golang.org/grpc@${GRPC_PATCH}" \
    && for bin in golangci-lint gocov gocov-xml gcov2lcov gremlins cyclonedx-gomod govulncheck goose migrate sqlc; do \
         test -x "/out/${bin}" || exit 1; \
         go version -m "/out/${bin}" | grep -qE "GOARCH=${target_arch}$" || exit 1; \
       done \
    && chmod 0755 /out/* \
    && rm -rf /tmp/gopath /tmp/go-build /tmp/src /root/.cache

FROM golang:${GO_VERSION}-trixie

ARG GO_VERSION=1.27

SHELL ["/bin/bash", "-euo", "pipefail", "-c"]

ENV HOME="/tmp" \
    GOROOT="/usr/local/go" \
    GOPATH="/go" \
    GOMODCACHE="/go/pkg/mod" \
    GOCACHE="/tmp/go-build" \
    GOLANGCI_LINT_CACHE="/tmp/golangci-cache" \
    GOTOOLCHAIN="local" \
    PATH="/usr/local/go/bin:/usr/local/bin:$PATH"

WORKDIR /workspace

RUN DEBIAN_FRONTEND=noninteractive apt-get update -qq \
    && DEBIAN_FRONTEND=noninteractive apt-get -y dist-upgrade \
    && DEBIAN_FRONTEND=noninteractive apt-get -y install --no-install-recommends --no-install-suggests \
        ca-certificates tzdata curl git bash \
    && apt-get clean \
    && DEBIAN_FRONTEND=noninteractive apt-get -y autoremove --purge \
    && rm -rf /var/lib/apt/lists/* /var/cache/apt/archives/* /root/.cache /tmp/*

COPY --from=tools-builder /out/ /usr/local/bin/

RUN groupadd -g 10001 appgroup \
    && useradd -u 10001 -g appgroup -m -d /home/appuser -s /usr/sbin/nologin appuser \
    && mkdir -p /workspace /go/pkg/mod \
    && chmod -R a+rX /usr/local/go /usr/local/bin /go \
    && chown -R 10001:10001 /workspace /go /home/appuser \
    && rm -rf /root/.cache /tmp/*

HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
    CMD go version >/dev/null && golangci-lint --version >/dev/null || exit 1

ARG BUILD_DATE=""
LABEL org.opencontainers.image.authors="Jesus Palencia <sinfallas@gmail.com> (Creado en Tecno Consultores)" \
      org.opencontainers.image.title="sinfallas/base-go" \
      org.opencontainers.image.description="Hardened non-root Go ${GO_VERSION} QA-11X v3.0 runner with golangci-lint v2, gocov, gocov-xml, gcov2lcov, gremlins, cyclonedx-gomod, govulncheck, goose, migrate and sqlc" \
      org.opencontainers.image.source="https://github.com/tecno-consultores/base-go" \
      org.opencontainers.image.url="https://hub.docker.com/r/sinfallas/base-go" \
      org.opencontainers.image.licenses="GPL-2.0-only" \
      org.opencontainers.image.version="${GO_VERSION}" \
      org.opencontainers.image.created="${BUILD_DATE}"

USER 10001:10001
CMD ["/bin/bash"]
