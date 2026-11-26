# Build, Generate & DX Guide (`opraying/alchemy`)

How to configure, generate, check, test, audit parity, and package `opraying/alchemy`.
Architecture invariants live in [`AGENTS.md`](AGENTS.md); the codegen contract lives in [`scripts/TRANSLATOR.md`](scripts/TRANSLATOR.md); the high-level package map lives in [`README.md`](README.md).

## 1. Prerequisites & Environment

- **MoonBit toolchain (`moon` / `moonc` v0.10.22+)** and **Node.js (>= 22)** / **Bun**: provided via `flake.nix` / `.envrc`.
- **NPM packages** (`alchemy@2.0.0-beta.87`, all 37 `@alchemy.run/*` packages, `effect@4.1.5`, `tsrs@7.1.0-beta.tsrs4`, `typescript@7.0.2`, `rolldown@1.3.3`): pinned in `package.json` / `bun.lock`.

```bash
./scripts/alchemy-build.sh setup
```

`moon.mod` specifies `preferred_target = "js"` and `supported_targets = "js"`; every script invokes `moon` with `--target js` explicitly.

## 2. Unified CLI & Forced Recipes

All workflows run through `./scripts/alchemy-build.sh` supporting the 6 standard verbs (`generate`, `check`, `test`, `build`, `run`, `pack`) and flags (`--with-deps`, `-j`, `--force`, `--help`).

| Command | Role |
| :--- | :--- |
| `./scripts/alchemy-build.sh setup` | Install JS/TS dependencies into `node_modules/`. |
| `./scripts/alchemy-build.sh generate [Pkg ...] [--with-deps] [-j N] [--force] [--check]` | Generate (or verify `--check`) all 56 provider packages + derive fixtures. |
| `./scripts/alchemy-build.sh check [Pkg ...]` | Run ONE `moon check --deny-warn --target js` process. |
| `./scripts/alchemy-build.sh test [args...]` | Run `moon test --target js` (supports `--release` and `-p opraying/alchemy/<Pkg>`). |
| `./scripts/alchemy-build.sh build <path> [args...]` | Build executable package with `moon build --target js`. |
| `./scripts/alchemy-build.sh run <path> [-- args...]` | Run package with `moon run --target js`. |
| `./scripts/alchemy-build.sh pack [--generate] [--check]` | Stage consumer tarball `_release/alchemy-<version>.tar.gz` via `scripts/pack-sdk.sh`. |
| `./scripts/alchemy-build.sh extern-abi` | Lint all `extern "js"` declarations (`scripts/check-extern-abi.mjs`). |
| `./scripts/alchemy-build.sh ref-defaults` | Verify `UpstreamReference` keys against `alchemy/*`. |
| `./scripts/alchemy-build.sh inference` | Run parallel `moonc check` type-inference matrix (`tests/inference`). |
| `./scripts/alchemy-build.sh infer-env [--prune] [--structs] [path]` | Auto-infer or prune `Has*` capability bounds. |
| `./scripts/alchemy-build.sh check-infer-env [--update]` | Self-test `infer-env.mjs` on `tests/infer-env`. |
| `./scripts/alchemy-build.sh gen-resource <dir> [--check]` | Derive `<dir>/resources.generated.mbt` from `/// @resource` structs. |
| `./scripts/alchemy-build.sh gen-schema <dir> [--check]` | Derive `<dir>/schemas.generated.mbt` from `/// @schema` types. |
| `./scripts/alchemy-build.sh gen-service <dir> [--check]` | Derive `<dir>/services.generated.mbt` from `/// @service` / `/// @env` structs. |
| `./scripts/alchemy-build.sh example` | Run `examples/{app,cloud-stack,combinators}` and verify `examples/module` (`tsc` + `node`). |
| `./scripts/alchemy-build.sh hermes` | Check neutral IIFE bundle purity of `examples/app` (`check-bundle.mjs`). |
| `./scripts/alchemy-build.sh parity --check` | Audit all 37 `@alchemy.run/*` + `alchemy/*` exports, docstrings, path hygiene, and surface ratchets. |

### Forced Recipes

| # | Situation | Command |
| :--- | :--- | :--- |
| **R1** | Regenerate one package | `./scripts/alchemy-build.sh generate <Pkg> --with-deps` then `./scripts/alchemy-build.sh check` |
| **R2** | Regenerate all generated bindings (untracked; required after a fresh clone) | `./scripts/alchemy-build.sh generate` then `./scripts/alchemy-build.sh check` |
| **R3** | Whole-module 0-warning check | `./scripts/alchemy-build.sh check` |
| **R4** | Runtime tests | `./scripts/alchemy-build.sh test` / `./scripts/alchemy-build.sh test --release` |
| **R5** | Invariant suite | `./scripts/check-tree.sh && ./scripts/alchemy-build.sh extern-abi && ./scripts/alchemy-build.sh ref-defaults && ./scripts/alchemy-build.sh inference && ./scripts/alchemy-build.sh parity --check` |
| **R6** | Full release CI gate | `./scripts/ci.sh` |
| **R7** | Consumer SDK tarball verification | `./scripts/alchemy-build.sh pack --check && ./scripts/test-sdk-consumer.sh` |
| **R14** | Force IR rebuild + regenerate | `./scripts/alchemy-build.sh generate --force` |
| **R15** | Refresh derive files only | `./scripts/alchemy-build.sh gen-resource <dir>` / `gen-schema <dir>` / `gen-service <dir>` |
