#!/usr/bin/env bash
# Main CI gate for mbt-alchemy.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

echo "==> 0. npm dependencies (alchemy, @alchemy.run/*, effect, typescript, rolldown)"
[[ -d node_modules/alchemy && -d node_modules/effect && -x node_modules/.bin/rolldown ]] || ./scripts/alchemy-build.sh setup

echo "==> 1. generated files are up to date (gen-alchemy, gen-resource, gen-schema, gen-service)"
./scripts/alchemy-build.sh generate --check

echo "==> 1b. extern \"js\" ABI lint"
./scripts/alchemy-build.sh extern-abi

echo "==> 1c. hand-written public API doc provenance check"
node scripts/stamp-handwritten-docs.mjs --check

echo "==> 1d. MoonBit idiom & overlay ratchet (when scripts/check-mbt-idioms.mjs present)"
if [[ -f scripts/check-mbt-idioms.mjs ]]; then
  node scripts/check-mbt-idioms.mjs .
fi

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

echo "==> 12. public API snapshot diff (when API_BASELINE_DIR is set)"
VERSION="$(sed -n 's/^version *= *"\([^"]*\)".*/\1/p' moon.mod | head -1)"
if [[ -n "${API_BASELINE_DIR:-}" ]]; then
  ./scripts/api-snapshot.sh diff "${API_BASELINE_DIR}"
else
  echo "api-snapshot: API_BASELINE_DIR not set (module version ${VERSION}); skipping step 12"
fi

echo "ci: ok"
