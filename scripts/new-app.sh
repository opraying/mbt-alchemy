#!/usr/bin/env bash
# Scaffold a minimal idiomatic MoonBit + Alchemy stack app under examples/<name>/.
# Usage: ./scripts/new-app.sh <name>
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

if [[ $# -ne 1 ]]; then
  echo "Usage: ./scripts/new-app.sh <name>" >&2
  exit 1
fi

NAME="$1"
if [[ ! "${NAME}" =~ ^[a-zA-Z0-9_-]+$ ]]; then
  echo "error: app name must match ^[a-zA-Z0-9_-]+$ (got '${NAME}')" >&2
  exit 1
fi

DIR="examples/${NAME}"
if [[ -e "${DIR}" ]]; then
  echo "error: ${DIR} already exists" >&2
  exit 1
fi

mkdir -p "${DIR}"

cat > "${DIR}/moon.pkg" <<'EOF'
import {
  "opraying/alchemy/Alchemy",
  "opraying/alchemy/Engine",
  "opraying/alchemy/State",
  "opraying/effect/Effect",
}

pkgtype(kind: "executable")

supported_targets = "js"
EOF

cat > "${DIR}/main.mbt" <<'EOF'
///|
fn main {
  let cls : @Alchemy.ResourceClass[Json] = @Alchemy.ResourceClass::make(
    "App.Queue",
  )
  let provider = @Alchemy.ProviderTag::succeed_json(
    cls,
    reconcile=fn(input) {
      @Effect.succeed(Json::object({ "url": Json::string("sqs://" + input.id()) }))
    },
    delete=fn(_) { @Effect.succeed(()) },
  )
  let state = @State.in_memory()
  let stack = @Alchemy.ConfiguredStack::create(
    "new-app-stack",
    providers=provider,
    state~,
    cls
    .create_json("events", Json::object({ "fifo": Json::boolean(true) }))
    .map(fn(r) { r.fqn() }),
  )
  let prog : @Effect.Effect[Unit, @Engine.EngineError, @Effect.NoEnv] = @Engine.deploy(
    stack,
    stage="dev",
  ).map(fn(fqn) { println("deployed: " + fqn) })
  let done : @Effect.Effect[Unit, @Effect.NoError, @Effect.NoEnv] = prog
    .exit()
    .map(fn(exit) {
      match exit {
        Success(_) => ()
        Failure(Fail(e)) => abort("app failed: " + e.to_string())
        Failure(_) => abort("app died")
      }
    })
  ignore(done.run_fork())
}
EOF

echo "Created ${DIR}/ (run with: ./scripts/alchemy-build.sh run ${DIR})"
