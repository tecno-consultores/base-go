#!/usr/bin/env bash
# Made by Sinfallas <sinfallas@gmail.com>
# Licence: GPL-2.0-only

set -euo pipefail

if [[ "$EUID" -eq 0 ]]; then
  printf '\033[0;31mERROR: NO debe ejecutarse como root.\033[0m\n' >&2
  exit 1
fi

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

readonly IMAGE_NAME="sinfallas/base-go"
readonly BUILDER_NAME="${BUILDER_NAME:-container-builder}"
readonly BAKE_FILE="${SCRIPT_DIR}/docker-bake.hcl"
readonly DEFAULT_VERSIONS=(1.26 1.27)
readonly LATEST_VERSION="${LATEST_VERSION:-1.27}"
readonly PLATFORMS="${PLATFORMS:-linux/arm64,linux/amd64}"
readonly TRIVY_IMAGE="aquasec/trivy:0.76.2@sha256:8f6bb947dbc528902e11f2f5be52f7b519f6a39d5d148f41166f2040499768fb"
readonly TRIVY_DB_REPOS="public.ecr.aws/aquasecurity/trivy-db:2,ghcr.io/aquasecurity/trivy-db:2,mirror.gcr.io/aquasec/trivy-db:2"
readonly TRIVY_JAVA_DB_REPOS="public.ecr.aws/aquasecurity/trivy-java-db:1,ghcr.io/aquasecurity/trivy-java-db:1,mirror.gcr.io/aquasec/trivy-java-db:1"

LOCAL_ONLY=0
VALIDATE_ONLY=0
ARM64_CHECK=0
PRINT_ONLY=0
CHECK_ONLY=0
BAKE_JOBS="${BAKE_JOBS:-2}"
SELECTED_VERSIONS=()

usage() {
  cat <<EOF
Uso: ${BASH_SOURCE[0]} [opciones] [versiones...]

Opciones:
  --local          Compila en plataforma local, valida example/ (positivo + negativo) + Trivy y etiqueta localmente sin publicar.
  --validate-only  Compila y valida example/ + Trivy sin etiquetar ni publicar.
  --arm64-check    Compila y valida linux/arm64 (Go ${LATEST_VERSION}) sin publicar.
  --print          Muestra el plan resuelto de docker-bake.hcl y sale.
  --check          Ejecuta docker buildx bake --check y trivy config sobre Dockerfile.
  -j, --jobs N     Concurrencia máxima de Bake (por defecto: ${BAKE_JOBS}).
  -h, --help       Muestra esta ayuda.

Versiones soportadas (opcional, por defecto todas): ${DEFAULT_VERSIONS[*]}
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --local)
      LOCAL_ONLY=1
      shift
      ;;
    --validate-only)
      VALIDATE_ONLY=1
      shift
      ;;
    --arm64-check)
      ARM64_CHECK=1
      shift
      ;;
    --print)
      PRINT_ONLY=1
      shift
      ;;
    --check)
      CHECK_ONLY=1
      shift
      ;;
    -j | --jobs)
      if [[ $# -lt 2 || ! "$2" =~ ^[1-9][0-9]*$ ]]; then
        printf '\033[0;31mERROR: --jobs requiere un entero positivo.\033[0m\n' >&2
        exit 1
      fi
      BAKE_JOBS="$2"
      shift 2
      ;;
    -h | --help)
      usage
      exit 0
      ;;
    1.26 | 1.27)
      SELECTED_VERSIONS+=("$1")
      shift
      ;;
    go-1-26 | go-1-27)
      ver="${1#go-}"
      SELECTED_VERSIONS+=("${ver//-/.}")
      shift
      ;;
    *)
      printf '\033[0;31mERROR: Opción o versión desconocida: %s\033[0m\n' "$1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

if [[ "${#SELECTED_VERSIONS[@]}" -eq 0 ]]; then
  SELECTED_VERSIONS=("${DEFAULT_VERSIONS[@]}")
fi

GO_VERSIONS_CSV="$(IFS=,; printf '%s' "${SELECTED_VERSIONS[*]}")"
readonly LOCAL_ONLY VALIDATE_ONLY ARM64_CHECK PRINT_ONLY CHECK_ONLY BAKE_JOBS GO_VERSIONS_CSV

case "$(uname -m)" in
  x86_64 | amd64) HOST_PLATFORM="linux/amd64" ;;
  aarch64 | arm64) HOST_PLATFORM="linux/arm64" ;;
  *)
    printf '\033[0;31mERROR: Arquitectura de host no soportada: %s.\033[0m\n' "$(uname -m)" >&2
    exit 1
    ;;
esac
readonly HOST_PLATFORM

CREATED_BUILDER=0
ACTIVE_TMP_DIR=""
limpiar_recursos_temporales() {
  local v
  for v in "${SELECTED_VERSIONS[@]}"; do
    docker image rm -f "${IMAGE_NAME}:validate-${v}" >/dev/null 2>&1 || true
  done
  docker image rm -f "${IMAGE_NAME}:validate-arm64-${LATEST_VERSION}" >/dev/null 2>&1 || true
  if [[ -n "$ACTIVE_TMP_DIR" && -d "$ACTIVE_TMP_DIR" ]]; then
    rm -rf "$ACTIVE_TMP_DIR" >/dev/null 2>&1 || true
  fi
  if [[ "$CREATED_BUILDER" -eq 1 ]]; then
    docker buildx rm -f "$BUILDER_NAME" >/dev/null 2>&1 || true
    CREATED_BUILDER=0
  fi
}
trap limpiar_recursos_temporales EXIT

if ! docker info >/dev/null 2>&1 || ! docker buildx version >/dev/null 2>&1; then
  printf '\033[0;31mERROR: Docker o docker buildx no están disponibles.\033[0m\n' >&2
  exit 1
fi

if [[ ! -f "${SCRIPT_DIR}/Dockerfile" || ! -f "$BAKE_FILE" || ! -f "${SCRIPT_DIR}/example/go.mod" ]]; then
  printf '\033[0;31mERROR: Faltan Dockerfile, docker-bake.hcl o example/go.mod en %s.\033[0m\n' "$SCRIPT_DIR" >&2
  exit 1
fi

CURRENT_DATE="${BUILD_DATE:-$(date -u +'%Y-%m-%dT%H:%M:%SZ')}"
readonly CURRENT_DATE

auditar_trivy_config() {
  printf '\033[1;33m==> Auditando Dockerfile con Trivy config...\033[0m\n'
  docker run --rm --restart=no --network none \
    -v "${SCRIPT_DIR}:/src:ro" \
    "$TRIVY_IMAGE" config \
    --file-patterns 'dockerfile:^Dockerfile.*$' \
    --severity HIGH,CRITICAL \
    --exit-code 1 \
    /src
}

if [[ "$PRINT_ONLY" -eq 1 ]]; then
  env IMAGE_NAME="$IMAGE_NAME" BUILD_DATE="$CURRENT_DATE" HOST_PLATFORM="$HOST_PLATFORM" \
    PLATFORMS="$PLATFORMS" GO_VERSIONS="$GO_VERSIONS_CSV" LATEST_VERSION="$LATEST_VERSION" \
    docker buildx bake --file "$BAKE_FILE" --print validate validate-arm64 release
  exit 0
fi

if [[ "$CHECK_ONLY" -eq 1 ]]; then
  env IMAGE_NAME="$IMAGE_NAME" BUILD_DATE="$CURRENT_DATE" HOST_PLATFORM="$HOST_PLATFORM" \
    PLATFORMS="$PLATFORMS" GO_VERSIONS="$GO_VERSIONS_CSV" LATEST_VERSION="$LATEST_VERSION" \
    docker buildx bake --file "$BAKE_FILE" --check validate release
  auditar_trivy_config
  exit 0
fi

asegurar_builder() {
  local platforms_info
  if ! docker buildx inspect "$BUILDER_NAME" >/dev/null 2>&1; then
    docker buildx create --name "$BUILDER_NAME" --driver docker-container --bootstrap >/dev/null
    CREATED_BUILDER=1
  fi
  platforms_info="$(docker buildx inspect --bootstrap "$BUILDER_NAME")"
  if [[ "$platforms_info" != *"linux/arm64"* || "$platforms_info" != *"linux/amd64"* ]]; then
    docker run --privileged --rm tonistiigi/binfmt --install all
    docker buildx inspect --bootstrap "$BUILDER_NAME" >/dev/null
  fi
}

validar_imagen() {
  local go_ver="$1"
  local test_tag="$2"
  local expected_arch="${3:-}"
  local host_uid host_gid source_label tmp_dir mod_dir
  host_uid="$(id -u)"
  host_gid="$(id -g)"

  printf '\033[1;33m==> Validando %s (Go %s, no-root, read-only, air-gapped, positivo + negativo)...\033[0m\n' "$test_tag" "$go_ver"
  source_label="$(docker image inspect --format '{{index .Config.Labels "org.opencontainers.image.source"}}' "$test_tag")"
  if [[ "$source_label" != "https://github.com/tecno-consultores/base-go" ]]; then
    printf '\033[0;31mERROR: Label oci.source inesperado: %s\033[0m\n' "$source_label" >&2
    exit 1
  fi

  docker run --rm --restart=no --network none --read-only \
    --tmpfs /tmp:rw,exec,nosuid,nodev \
    -e "EXPECTED_GO=${go_ver}" \
    -e "EXPECTED_ARCH=${expected_arch}" \
    "$test_tag" bash -euo pipefail -c '
      [[ "$(id -u)" -eq 10001 ]]
      if [[ -n "${EXPECTED_ARCH}" ]]; then
        [[ "$(uname -m)" == "${EXPECTED_ARCH}" ]]
      fi
      go version | grep -q "go${EXPECTED_GO}"
      golangci-lint --version >/dev/null
      [[ -x /usr/local/bin/gocov ]]
      [[ -x /usr/local/bin/gocov-xml ]]
      [[ -x /usr/local/bin/gcov2lcov ]]
      gremlins --version >/dev/null
      cyclonedx-gomod version >/dev/null
      govulncheck -version >/dev/null
      goose -version >/dev/null
      migrate -version >/dev/null 2>&1
      sqlc version >/dev/null
    '

  tmp_dir="$(mktemp -d)"
  ACTIVE_TMP_DIR="$tmp_dir"
  mod_dir="${tmp_dir}/gomod"
  mkdir -p "$mod_dir"

  # Warm-up Go module cache online (github.com/google/uuid)
  docker run --rm --restart=no \
    -u "${host_uid}:${host_gid}" \
    -e HOME=/tmp \
    -e GOMODCACHE=/go/pkg/mod \
    -v "${SCRIPT_DIR}/example:/workspace:ro" \
    -v "${mod_dir}:/go/pkg/mod" \
    -w /workspace \
    "$test_tag" \
    go mod download

  # Air-gapped read-only positive + negative verification
  docker run --rm --restart=no \
    --network none \
    --read-only \
    --tmpfs /tmp:rw,exec,nosuid,nodev \
    -u "${host_uid}:${host_gid}" \
    -e HOME=/tmp \
    -e GOMODCACHE=/go/pkg/mod \
    -e GOCACHE=/tmp/go-build \
    -e GOLANGCI_LINT_CACHE=/tmp/golangci-cache \
    -e "HOST_ARCH=$(uname -m)" \
    -v "${SCRIPT_DIR}/example:/workspace:ro" \
    -v "${mod_dir}:/go/pkg/mod:ro" \
    -w /workspace \
    "$test_tag" \
    bash -euo pipefail -c '
      go vet -mod=readonly ./discount/...
      golangci-lint run --modules-download-mode=readonly ./discount/...
      if [[ "$(uname -m)" == "${HOST_ARCH}" ]]; then
        go test -mod=readonly -race -covermode=atomic -coverprofile=/tmp/coverage.out ./discount/...
      else
        go test -mod=readonly -covermode=atomic -coverprofile=/tmp/coverage.out ./discount/...
      fi
      gocov convert /tmp/coverage.out | gocov-xml > /tmp/coverage.cobertura.xml
      gcov2lcov -infile=/tmp/coverage.out -outfile=/tmp/lcov.info
      [[ -s /tmp/coverage.cobertura.xml ]]
      grep -q "<coverage" /tmp/coverage.cobertura.xml
      [[ -s /tmp/lcov.info ]]
      grep -q "^SF:" /tmp/lcov.info
      cyclonedx-gomod mod -licenses -json -output /tmp/bom.json
      [[ -s /tmp/bom.json ]]
      grep -q "CycloneDX" /tmp/bom.json
      grep -q "github.com/google/uuid" /tmp/bom.json
      if [[ "$(uname -m)" == "${HOST_ARCH}" ]]; then
        gremlins unleash --threshold-efficacy 80 ./discount | tee /tmp/gremlins.out
        grep -q "Test efficacy:" /tmp/gremlins.out
      fi

      # Negativos: golangci-lint y gremlins deben fallar sobre negative_fixtures/
      if (cd /workspace/negative_fixtures && golangci-lint run --config /workspace/.golangci.yml --modules-download-mode=readonly . >/dev/null 2>&1); then
        echo "ERROR: golangci-lint no falló en negative_fixtures/" >&2
        exit 1
      fi
      if [[ "$(uname -m)" == "${HOST_ARCH}" ]]; then
        if (cd /workspace/negative_fixtures && gremlins unleash --threshold-efficacy 80 . >/dev/null 2>&1); then
          echo "ERROR: gremlins no falló en negative_fixtures/" >&2
          exit 1
        fi
      fi
    '

  chmod -R u+w "$tmp_dir" 2>/dev/null || true
  rm -rf "$tmp_dir"
  ACTIVE_TMP_DIR=""

  printf '\033[1;33m==> Auditando %s con Trivy image (HIGH/CRITICAL = 0)...\033[0m\n' "$test_tag"
  docker run --rm --restart=no \
    -v /var/run/docker.sock:/var/run/docker.sock:ro \
    -v qa11x_trivy_cache:/root/.cache/trivy \
    "$TRIVY_IMAGE" image \
    --db-repository "$TRIVY_DB_REPOS" \
    --java-db-repository "$TRIVY_JAVA_DB_REPOS" \
    --severity HIGH,CRITICAL \
    --ignore-unfixed \
    --exit-code 1 \
    "$test_tag"
}

asegurar_builder
auditar_trivy_config

if [[ "$ARM64_CHECK" -eq 1 ]]; then
  printf '\033[1;34m==> [ARM64] Compilando y validando Go %s (linux/arm64)...\033[0m\n' "$LATEST_VERSION"
  env IMAGE_NAME="$IMAGE_NAME" BUILD_DATE="$CURRENT_DATE" HOST_PLATFORM="$HOST_PLATFORM" \
    PLATFORMS="$PLATFORMS" GO_VERSIONS="$GO_VERSIONS_CSV" LATEST_VERSION="$LATEST_VERSION" \
    docker buildx bake --builder "$BUILDER_NAME" --file "$BAKE_FILE" --jobs "$BAKE_JOBS" validate-arm64
  validar_imagen "$LATEST_VERSION" "${IMAGE_NAME}:validate-arm64-${LATEST_VERSION}" "aarch64"
  printf '\033[1;32m✔ Validación linux/arm64 completada con éxito.\033[0m\n'
  exit 0
fi

printf '\033[1;34m==> [1/3] Compilando Go %s en %s con docker buildx bake (jobs=%s)...\033[0m\n' "${SELECTED_VERSIONS[*]}" "$HOST_PLATFORM" "$BAKE_JOBS"
env IMAGE_NAME="$IMAGE_NAME" BUILD_DATE="$CURRENT_DATE" HOST_PLATFORM="$HOST_PLATFORM" \
  PLATFORMS="$PLATFORMS" GO_VERSIONS="$GO_VERSIONS_CSV" LATEST_VERSION="$LATEST_VERSION" \
  docker buildx bake --builder "$BUILDER_NAME" --file "$BAKE_FILE" --jobs "$BAKE_JOBS" validate

printf '\033[1;34m==> [2/3] Validando Go %s...\033[0m\n' "${SELECTED_VERSIONS[*]}"
for ver in "${SELECTED_VERSIONS[@]}"; do
  validar_imagen "$ver" "${IMAGE_NAME}:validate-${ver}"
done

if [[ "$LOCAL_ONLY" -eq 1 ]]; then
  for ver in "${SELECTED_VERSIONS[@]}"; do
    docker tag "${IMAGE_NAME}:validate-${ver}" "${IMAGE_NAME}:${ver}"
    if [[ "$ver" == "$LATEST_VERSION" ]]; then
      docker tag "${IMAGE_NAME}:validate-${ver}" "${IMAGE_NAME}:latest"
    fi
  done
  printf '\033[1;32m✔ Imágenes locales certificadas y etiquetadas (%s).\033[0m\n' "${SELECTED_VERSIONS[*]}"
  exit 0
fi

if [[ "$VALIDATE_ONLY" -eq 1 ]]; then
  printf '\033[1;32m✔ Validación local completada (--validate-only).\033[0m\n'
  exit 0
fi

printf '\033[1;34m==> [2.5/3] Validación previa linux/arm64 (Go %s) antes de publicar...\033[0m\n' "$LATEST_VERSION"
env IMAGE_NAME="$IMAGE_NAME" BUILD_DATE="$CURRENT_DATE" HOST_PLATFORM="$HOST_PLATFORM" \
  PLATFORMS="$PLATFORMS" GO_VERSIONS="$GO_VERSIONS_CSV" LATEST_VERSION="$LATEST_VERSION" \
  docker buildx bake --builder "$BUILDER_NAME" --file "$BAKE_FILE" --jobs "$BAKE_JOBS" validate-arm64
validar_imagen "$LATEST_VERSION" "${IMAGE_NAME}:validate-arm64-${LATEST_VERSION}" "aarch64"

printf '\033[1;34m==> [3/3] Publicando Go %s multi-arch (%s)...\033[0m\n' "${SELECTED_VERSIONS[*]}" "$PLATFORMS"
env IMAGE_NAME="$IMAGE_NAME" BUILD_DATE="$CURRENT_DATE" HOST_PLATFORM="$HOST_PLATFORM" \
  PLATFORMS="$PLATFORMS" GO_VERSIONS="$GO_VERSIONS_CSV" LATEST_VERSION="$LATEST_VERSION" \
  docker buildx bake --builder "$BUILDER_NAME" --file "$BAKE_FILE" --jobs "$BAKE_JOBS" --push release

printf '\033[1;32mfinalizado...\033[0m\n'
exit 0
