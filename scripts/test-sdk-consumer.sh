#!/usr/bin/env bash
# Unpack the staged SDK tarball into a temporary moon.work consumer project and verify end-to-end build & execution.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
command -v moon >/dev/null 2>&1 || export PATH="${HOME}/.moon/bin:/opt/homebrew/bin:${PATH}"

ROOT="$(pwd)"
if [[ ! -d "${ROOT}/node_modules/alchemy" || ! -d "${ROOT}/node_modules/effect" ]]; then
  echo "error: node_modules missing; run ./scripts/alchemy-build.sh setup" >&2
  exit 1
fi

VERSION="$(sed -n 's/^version *= *"\([^"]*\)".*/\1/p' moon.mod | head -1)"
VERSION="${VERSION:-0.1.0}"

WORK="$(mktemp -d "${TMPDIR:-/tmp}/alchemy-sdk-consumer.XXXXXX")"
trap 'rm -rf "${WORK}"' EXIT

mkdir -p _release
TARBALL="${ROOT}/_release/alchemy-${VERSION}.tar.gz"
if [[ "${ALCHEMY_SDK_REUSE:-0}" != 1 || ! -f "${TARBALL}" ]]; then
  echo "==> packing SDK (${VERSION})"
  ./scripts/pack-sdk.sh
fi

SDK="alchemy-${VERSION}"
tar -xzf "${TARBALL}" -C "${WORK}"

for excluded in examples tests scripts node_modules bun.lock flake.nix flake.lock .zed .envrc .mooncakes package.json package-lock.json tsconfig.json; do
  if [[ -e "${WORK}/${SDK}/${excluded}" ]]; then
    echo "error: packed SDK contains excluded path '${excluded}'" >&2
    exit 1
  fi
done

DEMO="${WORK}/hello-alchemy"
mkdir -p "${DEMO}"

ln -s "${ROOT}/node_modules" "${WORK}/node_modules"
ln -s "${ROOT}/node_modules" "${DEMO}/node_modules"
if [[ -d "${ROOT}/.mooncakes" ]]; then
  ln -s "${ROOT}/.mooncakes" "${WORK}/${SDK}/.mooncakes"
  ln -s "${ROOT}/.mooncakes" "${DEMO}/.mooncakes"
fi

cat > "${WORK}/package.json" <<'EOF'
{ "type": "module" }
EOF
cat > "${DEMO}/package.json" <<'EOF'
{ "type": "module" }
EOF

cat > "${WORK}/moon.work" <<EOF
members = [
  "${SDK}",
  "hello-alchemy",
]
EOF

cat > "${DEMO}/moon.mod" <<EOF
name = "demo/hello-alchemy"
version = "0.1.0"
import {
  "opraying/alchemy@${VERSION}",
  "opraying/effect@0.6.0",
}
preferred_target = "js"
supported_targets = "js"
EOF

cat > "${DEMO}/moon.pkg" <<'EOF'
import {
  "opraying/alchemy/Alchemy",
  "opraying/alchemy/Engine",
  "opraying/alchemy/State",
  "opraying/alchemy/GitHub",
  "opraying/effect/Effect",
}

pkgtype(kind: "executable")

supported_targets = "js"
EOF

cat > "${DEMO}/main.mbt" <<'EOF'
///|
fn main {
  let cls : @Alchemy.ResourceClass[Json] = @Alchemy.ResourceClass::make(
    "Demo.Bucket",
  )
  let provider = @Alchemy.ProviderTag::succeed_json(
    cls,
    reconcile=fn(input) {
      @Effect.succeed(Json::object({ "id": Json::string(input.id()) }))
    },
    delete=fn(_) { @Effect.succeed(()) },
  )
  let prog : @Effect.Effect[
    Json,
    @Effect.NoError,
    @Alchemy.StackEnv[@Effect.Provided[@Alchemy.ProviderOf[Json]]],
  ] = cls
    .create_json("assets", Json::object({ "acl": Json::string("private") }))
    .map(fn(r) { Json::object({ "fqn": Json::string(r.fqn()) }) })
  let _gh_layer : @Effect.Layer[
    _,
    _,
    @Alchemy.StackEnv[@GitHub.Providers],
  ] = @GitHub.repository_provider()
  let stack = @Alchemy.ConfiguredStack::create(
    "consumer-stack",
    providers=provider,
    state=@State.in_memory(),
    prog,
  )
  let exec : @Effect.Effect[Unit, @Engine.EngineError, @Effect.NoEnv] = @Engine.deploy(
    stack,
    stage="dev",
  ).map(fn(out) { println("alchemy sdk consumer: ok (" + out.stringify() + ")") })
  let done : @Effect.Effect[Unit, @Effect.NoError, @Effect.NoEnv] = exec
    .exit()
    .map(fn(exit) {
      match exit {
        Success(_) => ()
        Failure(Fail(e)) => abort("consumer failed: " + e.to_string())
        Failure(_) => abort("consumer died")
      }
    })
  ignore(done.run_fork())
}
EOF

echo "==> moon check + release build + node run via workspace"
(
  cd "${DEMO}"
  moon check . --target js --deny-warn
  moon build . --target js --release
)

OUT_JS="$(find "${WORK}" -path '*/release/build/*' -name 'hello-alchemy.js' | head -1)"
if [[ -z "${OUT_JS}" || ! -f "${OUT_JS}" ]]; then
  echo "error: built JS artifact not found under ${WORK}" >&2
  exit 1
fi

ACTUAL="$(node "${OUT_JS}" | grep '^alchemy sdk consumer:' | tail -1 || true)"
EXPECTED='alchemy sdk consumer: ok ({"fqn":"assets"})'
echo "${ACTUAL}"
if [[ "${ACTUAL}" != "${EXPECTED}" ]]; then
  echo "error: output mismatch: expected '${EXPECTED}', got '${ACTUAL}'" >&2
  exit 1
fi
echo "test-sdk-consumer: ok"
