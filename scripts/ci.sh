#!/usr/bin/env bash
# Main CI gate for mbt-alchemy.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

# opraying/* dependencies resolve from the self-hosted local registry when it
# is checked out beside this repo (same layout as the other mbt-* repos).
registry_env="$(cd ../.. && pwd)/mbt-platforms/local-registry/env.sh"
if [[ -z "${MOON_HOME:-}" && -f "${registry_env}" ]]; then
  # shellcheck source=/dev/null
  source "${registry_env}"
fi

echo "==> 0. npm dependencies (alchemy, @alchemy.run/*, effect, typescript, rolldown)"
[[ -d node_modules/alchemy && -d node_modules/effect && -x node_modules/.bin/rolldown ]] || ./scripts/alchemy-build.sh setup

echo "==> 1. generate (write-if-changed; recreates untracked bindings on a cold checkout)"
./scripts/alchemy-build.sh generate

echo "==> 1b. extern \"js\" ABI lint"
./scripts/alchemy-build.sh extern-abi

echo "==> 1b2. runtime export audit (every lazy import()/export a generated binding uses)"
./scripts/alchemy-build.sh runtime-exports

echo "==> 1c. hand-written public API doc provenance check"
node scripts/stamp-handwritten-docs.mjs --check

echo "==> 1d. MoonBit idiom & overlay ratchet (when scripts/check-mbt-idioms.mjs present)"
if [[ -f scripts/check-mbt-idioms.mjs ]]; then
  node scripts/check-mbt-idioms.mjs .
fi

echo "==> 1d2. moonfmt (tracked MoonBit sources)"
./scripts/check-fmt.sh

echo "==> 1e. UpstreamReference default check"
./scripts/alchemy-build.sh ref-defaults

echo "==> 1f. tree integrity (scripts/check-tree.sh)"
./scripts/check-tree.sh

echo "==> 2. whole-module 0-warning check (single moon process)"
./scripts/alchemy-build.sh check

echo "==> 3. package tests (debug)"
./scripts/alchemy-build.sh test

echo "==> 4. package tests (--release)"
./scripts/alchemy-build.sh test --release

echo "==> 5. type-inference matrix"
./scripts/alchemy-build.sh inference

echo "==> 6. infer-env self-test"
./scripts/alchemy-build.sh check-infer-env

echo "==> 7. runnable examples + TypeScript module consumer"
./scripts/alchemy-build.sh example

echo "==> 8. no stray TypeScript or JavaScript sources"
stray="$(git ls-files --cached --others --exclude-standard -- '*.ts' '*.js' '*.mts' '*.cjs' | while read -r f; do [[ -e "$f" ]] && echo "$f"; done | grep -v '^examples/module/consumer\.ts$' || true)"
if [[ -n "${stray}" ]]; then
  echo "unexpected TypeScript / JavaScript sources:" >&2
  echo "${stray}" >&2
  exit 1
fi

echo "==> 9. neutral IIFE bundle purity (+ Hermes bytecode if hermesc present)"
./scripts/alchemy-build.sh hermes

echo "==> 10. .moonignore packaging check"
./scripts/alchemy-build.sh publish-check

echo "==> 11. Alchemy v2 <-> MoonBit API parity & provenance check"
./scripts/alchemy-build.sh parity --check

baseline="${API_BASELINE_DIR:-}"
VERSION="$(sed -n 's/^version *= *"\([^"]*\)".*/\1/p' moon.mod | head -1)"
if [[ -z "$baseline" ]]; then
  cand="$(cd ../.. && pwd)/mbt-platforms/api-baselines/alchemy/${VERSION}"
  if [[ -d "$cand" ]]; then
    baseline="$cand"
  else
    common_dir="$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null || true)"
    primary_root="${common_dir%/.git}"
    if [[ -n "$primary_root" && -d "$primary_root/../../mbt-platforms/api-baselines/alchemy/${VERSION}" ]]; then
      baseline="$(cd "$primary_root/../.." && pwd)/mbt-platforms/api-baselines/alchemy/${VERSION}"
    else
      baseline="$cand"
    fi
  fi
fi
if [[ -d "$baseline" ]]; then
  echo "==> 12. public API diff vs $baseline"
  ./scripts/api-snapshot.sh diff "$baseline"
else
  echo "==> 12. public API diff skipped (no baseline at $baseline; set API_BASELINE_DIR)"
fi

cc_script="$(cd ../.. && pwd)/mbt-platforms/scripts/check-callability.mjs"
if [[ -f "$cc_script" ]]; then
  echo "==> 13. .mbti API callability ratchet ($cc_script)"
  node "$cc_script" --repo mbt-alchemy
elif [[ "${SKIP_CALLABILITY:-0}" != "1" ]]; then
  echo "FAIL: check-callability.mjs not found at $cc_script (set SKIP_CALLABILITY=1 to bypass)" >&2
  exit 1
fi

echo "ci: ok"
