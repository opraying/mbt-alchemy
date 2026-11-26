#!/usr/bin/env bash
# Unified generate, check, test, build, run, example, hermes, publish-check, and pack CLI for mbt-alchemy.
#
# Usage:
#   ./scripts/alchemy-build.sh setup
#   ./scripts/alchemy-build.sh generate [Pkg ...] [--with-deps] [-j N|--jobs N] [--force] [--check]
#   ./scripts/alchemy-build.sh check [Pkg ...]
#   ./scripts/alchemy-build.sh test [moon test args...]
#   ./scripts/alchemy-build.sh build <path> [args...]
#   ./scripts/alchemy-build.sh run <path> [-- args...]
#   ./scripts/alchemy-build.sh pack [--generate] [--check] [-j N]
#   ./scripts/alchemy-build.sh publish-check
#   ./scripts/alchemy-build.sh example
#   ./scripts/alchemy-build.sh hermes
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
cd "${REPO_ROOT}"

TARGET="${MOON_TARGET:-js}"
command -v moon >/dev/null 2>&1 || export PATH="${HOME}/.moon/bin:/opt/homebrew/bin:${PATH}"

usage() {
  cat <<'EOF'
Usage:
  ./scripts/alchemy-build.sh <command> [args...]

Core commands:
  generate [Pkg ...] [--with-deps] [-j N|--jobs N] [--force] [--check]
                           Run gen-alchemy, gen-resource, gen-schema, and gen-service (all or named packages).
  check [Pkg ...]          Run ONE `moon check --deny-warn --target js` (whole module or named Pkg ...).
  test [args...]           Run `moon test --target js` (on Node, against alchemy + @alchemy.run/*).
  build <path> [args...]   Run `moon build <path> --target js`.
  run <path> [-- args...]  Run `moon run <path> --target js`.
  pack [--generate] [--check] [-j N]
                           Stage consumer SDK tarball under _release/.

Alchemy & quality commands:
  setup                    Install npm deps (`alchemy`, `@alchemy.run/*`, `effect`, `tsrs`, `rolldown`, `typescript`).
  generated [--check]      Alias for `generate [--check]`.
  extern-abi [args...]     Lint all non-test `extern "js"` signatures against MoonBit JS ABI rules.
  runtime-exports [Pkg ...] [--strict]
                           Import every upstream module a generated binding loads and verify each export exists with the expected shape.
  ref-defaults [args...]   Verify `UpstreamReference` defaults against live `alchemy/*` runtime values.
  inference [case ...]     Run the type-inference matrix (`tests/inference/cases`) in parallel.
  infer-env [flags] [path] Write/prune `fn[R : Has*]` capability bounds from compiler diagnostics.
  check-infer-env          Self-test `infer-env` on `tests/infer-env`.
  gen-resource <pkg> [...] "`/// @resource`" structs -> `<pkg>/resources.generated.mbt`.
  gen-schema <pkg> [...]   "`/// @schema`" types -> `<pkg>/schemas.generated.mbt`.
  gen-service <pkg> [...]  "`/// @service`" / "`/// @env`" structs -> `<pkg>/services.generated.mbt`.
  dts <pkg> <out> <exp..>  Emit TypeScript `.d.ts` for an exported MoonBit module.
  inspect [flags] [flt...] Re-extract sharded semantic IR via `tsrs` (`scripts/tsrs-ir.mjs`).
  example                  Run examples/{app,cloud-stack,combinators} and typecheck examples/module TS consumer.
  hermes                   Bundle examples/app into a neutral IIFE (`rolldown`) and compile to Hermes bytecode if available.
  parity [args...]         Audit upstream `alchemy/*` + 37 `@alchemy.run/*` packages vs MoonBit packages.
  publish-check            Verify tree invariants, extern ABI, generated freshness, 0-warn check, and `.moonignore` archive.
EOF
}

need_npm() {
  if [[ ! -d node_modules/alchemy || ! -d node_modules/effect ]]; then
    echo "node_modules/alchemy or node_modules/effect is missing: run ./scripts/alchemy-build.sh setup" >&2
    exit 1
  fi
}

strip_pkg_prefix() {
  local p="$1"
  p="${p#opraying/alchemy/}"
  p="${p#alchemy/}"
  printf '%s\n' "${p}"
}

find_hermesc() {
  local candidate="${HERMESC:-}"
  if [[ -z "${candidate}" && -n "${HERMES_KIT_DIR:-}" ]]; then
    candidate="${HERMES_KIT_DIR}/bin/hermesc"
  fi
  if [[ -z "${candidate}" ]] && command -v hermesc >/dev/null 2>&1; then
    candidate="$(command -v hermesc)"
  fi
  if [[ -n "${candidate}" && -x "${candidate}" ]]; then
    printf '%s\n' "${candidate}"
  elif [[ -n "${candidate}" ]]; then
    echo "hermes: ${candidate} is not an executable" >&2
    return 1
  fi
}

RESOURCE_PKGS=()
[[ -d tests/resource_derive ]] && RESOURCE_PKGS+=(tests/resource_derive)
SCHEMA_PKGS=()
[[ -d tests/schema_derive ]] && SCHEMA_PKGS+=(tests/schema_derive)
SERVICE_PKGS=()
[[ -d tests/service_derive ]] && SERVICE_PKGS+=(tests/service_derive)

run_generate() {
  need_npm
  local check_flag=()
  local pkgs=()
  local do_force=0
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --check)
        check_flag=(--check)
        shift
        ;;
      --with-deps)
        shift
        ;;
      --force)
        do_force=1
        shift
        ;;
      -j|--jobs)
        if [[ $# -lt 2 || ! "$2" =~ ^[1-9][0-9]*$ ]]; then
          echo "error: $1 requires a positive integer" >&2
          exit 1
        fi
        shift 2
        ;;
      -j*)
        local jval="${1#-j}"
        if [[ ! "${jval}" =~ ^[1-9][0-9]*$ ]]; then
          echo "error: -j requires a positive integer" >&2
          exit 1
        fi
        shift
        ;;
      --jobs=*)
        local jval="${1#--jobs=}"
        if [[ ! "${jval}" =~ ^[1-9][0-9]*$ ]]; then
          echo "error: --jobs requires a positive integer" >&2
          exit 1
        fi
        shift
        ;;
      -h|--help)
        usage
        exit 0
        ;;
      --*)
        echo "error: unknown flag for generate: $1" >&2
        exit 1
        ;;
      *)
        pkgs+=("$(strip_pkg_prefix "$1")")
        shift
        ;;
    esac
  done

  if [[ "${do_force}" -eq 1 && ${#check_flag[@]} -eq 0 ]]; then
    node scripts/tsrs-ir.mjs --refresh
  fi

  if [[ ${#pkgs[@]} -eq 0 ]]; then
    node scripts/gen-alchemy.mjs ${check_flag[@]+"${check_flag[@]}"}
    local p
    for p in ${RESOURCE_PKGS[@]+"${RESOURCE_PKGS[@]}"}; do
      node scripts/gen-resource.mjs "${p}" ${check_flag[@]+"${check_flag[@]}"}
    done
    for p in ${SCHEMA_PKGS[@]+"${SCHEMA_PKGS[@]}"}; do
      node scripts/gen-schema.mjs "${p}" ${check_flag[@]+"${check_flag[@]}"}
    done
    for p in ${SERVICE_PKGS[@]+"${SERVICE_PKGS[@]}"}; do
      node scripts/gen-service.mjs "${p}" ${check_flag[@]+"${check_flag[@]}"}
    done
  else
    local alchemy_args=()
    local p
    for p in "${pkgs[@]}"; do
      if [[ -d "${p}" && "${p}" == tests/resource_derive ]]; then
        node scripts/gen-resource.mjs "${p}" ${check_flag[@]+"${check_flag[@]}"}
      elif [[ -d "${p}" && "${p}" == tests/schema_derive ]]; then
        node scripts/gen-schema.mjs "${p}" ${check_flag[@]+"${check_flag[@]}"}
      elif [[ -d "${p}" && "${p}" == tests/service_derive ]]; then
        node scripts/gen-service.mjs "${p}" ${check_flag[@]+"${check_flag[@]}"}
      else
        alchemy_args+=(--pkg "${p}")
      fi
    done
    if [[ ${#alchemy_args[@]} -gt 0 ]]; then
      node scripts/gen-alchemy.mjs "${alchemy_args[@]}" ${check_flag[@]+"${check_flag[@]}"}
    fi
  fi
}

cmd="${1:-}"
[[ $# -gt 0 ]] && shift
case "${cmd}" in
  setup)
    if command -v bun >/dev/null 2>&1; then
      bun install --ignore-scripts
    elif command -v npm >/dev/null 2>&1; then
      npm install --ignore-scripts --legacy-peer-deps --no-audit --no-fund
    else
      echo "error: neither bun nor npm is on PATH" >&2
      exit 1
    fi
    ;;
  generate|generated)
    run_generate "$@"
    ;;
  check)
    PKGS=()
    for a in "$@"; do
      case "$a" in
        -h|--help) usage; exit 0 ;;
        *) PKGS+=("$(strip_pkg_prefix "$a")") ;;
      esac
    done
    if [[ ${#PKGS[@]} -eq 0 ]]; then
      moon check --deny-warn --target "${TARGET}"
    else
      moon check --deny-warn --target "${TARGET}" "${PKGS[@]}"
    fi
    ;;
  extern-abi)
    node scripts/check-extern-abi.mjs "$@"
    ;;
  runtime-exports)
    need_npm
    node scripts/check-runtime-exports.mjs "$@"
    ;;
  ref-defaults)
    need_npm
    node scripts/check-ref-defaults.mjs "$@"
    ;;
  test)
    need_npm
    moon test --target "${TARGET}" "$@"
    ;;
  build)
    if [[ $# -eq 0 ]]; then
      echo "error: build requires <path>" >&2
      exit 1
    fi
    if [[ "$1" == "-h" || "$1" == "--help" ]]; then
      usage
      exit 0
    fi
    moon build "$@" --target "${TARGET}"
    ;;
  run)
    if [[ $# -eq 0 ]]; then
      echo "error: run requires <path>" >&2
      exit 1
    fi
    if [[ "$1" == "-h" || "$1" == "--help" ]]; then
      usage
      exit 0
    fi
    moon run "$@" --target "${TARGET}"
    ;;
  inference)
    node scripts/check-inference.mjs "$@"
    ;;
  infer-env)
    node scripts/infer-env.mjs "$@"
    ;;
  check-infer-env)
    node scripts/check-infer-env.mjs "$@"
    ;;
  gen-resource)
    node scripts/gen-resource.mjs "$@"
    ;;
  gen-schema)
    node scripts/gen-schema.mjs "$@"
    ;;
  gen-service)
    node scripts/gen-service.mjs "$@"
    ;;
  dts)
    moon info --target "${TARGET}" >/dev/null
    node scripts/gen-dts.mjs "$@"
    ;;
  inspect)
    need_npm
    node scripts/tsrs-ir.mjs "$@"
    ;;
  parity)
    need_npm
    node scripts/check-parity.mjs "$@"
    ;;
  example)
    need_npm
    moon build examples/app examples/cloud-stack examples/combinators examples/module --target "${TARGET}" --release
    out="_build/js/release/build/examples"
    node "${out}/app/app.js" | grep '^app: ' | diff -u examples/app/expected.txt -
    echo "example: examples/app matches examples/app/expected.txt"
    node "${out}/cloud-stack/cloud-stack.js" | grep '^cloud-stack: ' | diff -u examples/cloud-stack/expected.txt -
    echo "example: examples/cloud-stack matches examples/cloud-stack/expected.txt"
    node "${out}/combinators/combinators.js" | grep '^combinators: ' | diff -u examples/combinators/expected.txt -
    echo "example: examples/combinators matches examples/combinators/expected.txt"
    moon info --target "${TARGET}" >/dev/null
    mkdir -p examples/module/dist
    cp "${out}/module/module.js" examples/module/dist/stack.js
    node scripts/gen-dts.mjs examples/module examples/module/dist/stack.d.ts deploy_plan describe_stack
    node examples/module/consumer.ts
    npx --no-install tsc -p .
    echo "example: consumer.ts type-checks and runs against examples/module/dist/stack.d.ts"
    ;;
  hermes)
    need_npm
    moon build examples/app --target "${TARGET}" --release
    mkdir -p examples/app/dist
    node scripts/check-bundle.mjs "_build/js/release/build/examples/app/app.js" "examples/app/dist/app.bundle.js" "examples/app/expected.txt"
    hermesc="$(find_hermesc)"
    if [[ -z "${hermesc}" ]]; then
      echo "hermes: SKIPPED bytecode step (no hermesc on PATH or HERMESC)"
      exit 0
    fi
    hbc="examples/app/dist/app.hbc"
    "${hermesc}" -O -emit-binary -out "${hbc}" "examples/app/dist/app.bundle.js"
    echo "hermes: compiled ${hbc} ($(wc -c <"${hbc}" | tr -d ' ') bytes)"
    ;;
  publish-check)
    ./scripts/check-tree.sh
    "$0" extern-abi
    "$0" generate --check
    "$0" check
    list="$(moon package --list --target-dir _build/publish-check 2>&1)"
    if grep -E '^(examples|tests|node_modules|scripts|\.zed|\.direnv|\.mooncakes|_build|_cache|_release|scratchpad)/|(^|/)pkg\.generated\.mbti$|(^|/)\.DS_Store$|^(bun\.lock|package\.json|package-lock\.json|tsconfig\.json|flake\.nix|flake\.lock|\.envrc)$' <<<"${list}" >&2; then
      echo "error: archive would ship excluded files (see .moonignore)" >&2
      exit 1
    fi
    echo "publish-check: ok ($(awk '/^[A-Za-z_.\/-]+$/{n++} END{print n+0}' <<<"${list}") files in the archive)"
    ;;
  pack)
    ./scripts/pack-sdk.sh "$@"
    ;;
  -h|--help|help|"")
    usage
    ;;
  *)
    echo "unknown command: ${cmd}" >&2
    usage >&2
    exit 2
    ;;
esac
