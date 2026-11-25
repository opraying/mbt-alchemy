#!/usr/bin/env bash
# Stage a clean consumer source SDK tarball under _release/.
#
# Usage:
#   ./scripts/pack-sdk.sh
#   ./scripts/pack-sdk.sh --generate
#   ./scripts/pack-sdk.sh --check
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
command -v moon >/dev/null 2>&1 || export PATH="${HOME}/.moon/bin:/opt/homebrew/bin:${PATH}"

DO_GENERATE=0
DO_CHECK=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --generate) DO_GENERATE=1; shift ;;
    --check) DO_CHECK=1; shift ;;
    -j|--jobs)
      if [[ $# -lt 2 || ! "$2" =~ ^[1-9][0-9]*$ ]]; then
        echo "error: $1 requires a positive integer" >&2
        exit 1
      fi
      shift 2
      ;;
    -j*)
      val="${1#-j}"
      if [[ ! "${val}" =~ ^[1-9][0-9]*$ ]]; then
        echo "error: -j requires a positive integer" >&2
        exit 1
      fi
      shift
      ;;
    --jobs=*)
      val="${1#--jobs=}"
      if [[ ! "${val}" =~ ^[1-9][0-9]*$ ]]; then
        echo "error: --jobs requires a positive integer" >&2
        exit 1
      fi
      shift
      ;;
    -h|--help)
      sed -n '2,8p' "$0"
      exit 0
      ;;
    *)
      echo "unknown arg: $1" >&2
      exit 1
      ;;
  esac
done

VERSION="$(sed -n 's/^version *= *"\([^"]*\)".*/\1/p' moon.mod | head -1)"
VERSION="${VERSION:-0.1.0}"
NAME="alchemy-${VERSION}"
OUT_ROOT="_release"
TARBALL="${OUT_ROOT}/${NAME}.tar.gz"
mkdir -p "${OUT_ROOT}"
TMP="$(mktemp -d "${OUT_ROOT}/.pack.XXXXXX")"
STAGE="${TMP}/${NAME}"
trap 'rm -rf "${TMP}"' EXIT

if [[ "${DO_GENERATE}" -eq 1 ]]; then
  echo "==> generate"
  ./scripts/alchemy-build.sh generate
fi

mkdir -p "${STAGE}"
rsync -a \
  --exclude '/examples/' \
  --exclude '/tests/' \
  --exclude '/scripts/' \
  --exclude '/node_modules/' \
  --exclude '/moon.work' \
  --exclude '/package.json' \
  --exclude '/package-lock.json' \
  --exclude '/bun.lock' \
  --exclude '/tsconfig.json' \
  --exclude '/flake.nix' \
  --exclude '/flake.lock' \
  --exclude '/.zed/' \
  --exclude '/.envrc' \
  --exclude '/.mooncakes/' \
  --exclude '.git/' \
  --exclude '.direnv/' \
  --exclude '_build/' \
  --exclude '_cache/' \
  --exclude '_release/' \
  --exclude '.worktrees/' \
  --exclude 'scratchpad/' \
  --exclude '**/pkg.generated.mbti' \
  --exclude '.DS_Store' \
  ./ "${STAGE}/"

for forbidden in examples tests scripts node_modules moon.work bun.lock flake.nix flake.lock .zed .envrc .mooncakes package.json package-lock.json tsconfig.json; do
  if [[ -e "${STAGE}/${forbidden}" ]]; then
    echo "error: staged SDK contains excluded path: ${forbidden}" >&2
    exit 1
  fi
done

if command -v pigz >/dev/null 2>&1; then
  tar -C "${TMP}" -cf - "${NAME}" | pigz -1 > "${TARBALL}"
else
  GZIP=-1 tar -C "${TMP}" -czf "${TARBALL}" "${NAME}"
fi
echo "wrote ${TARBALL}"

if [[ "${DO_CHECK}" -eq 1 ]]; then
  echo "==> moon check in staged SDK"
  if [[ -d .mooncakes ]]; then
    ln -s "$(pwd)/.mooncakes" "${STAGE}/.mooncakes"
  fi
  (
    cd "${STAGE}"
    moon check --deny-warn --target js
  )
fi
