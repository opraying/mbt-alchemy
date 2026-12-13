# alchemy (`mbt-alchemy`)

Alchemy v2 (`opraying/alchemy`, `js` target) built directly on `opraying/effect`. An `@Alchemy.ConfiguredStack[A]`, `@Alchemy.Resource[A]`, or `@Alchemy.Output[A, Req]` is the JavaScript Alchemy object itself with phantom type parameters; no second runtime and no generated `.ts`/`.js` glue.

## Layout

| Path | Role |
| --- | --- |
| `internal/ffi/ffi.mbt` | Shared `extern "js"` helpers (module-private), JS/Json/Map codecs, lazy `import()` bridges (`ffi_lazy_*`) |
| `Alchemy/`, `State/`, `Engine/`, `Secrets/`, `Auth/`, `Bundle/`, `Command/`, `Dns/`, `Util/`, `Async/`, `Interop/` | Hand-written core packages (`Async` is the **only** library package importing `moonbitlang/core/async`) |
| `Cloudflare*/`, `Aws*/`, `Gcp*/`, `Acme/`..`Turso/` | 56 generated provider packages (`<Pkg>/*.generated.mbt` symlinks into `generated/<Pkg>/`) |
| `generated/` | `opraying/mbt-generated` submodule (branch `alchemy`); `<Pkg>/*.generated.mbt` are tracked relative symlinks |
| `examples/`, `tests/` | `examples/{app,cloud-stack,combinators,module}`, `tests/{resource,schema,service}_derive`, `tests/infer-env/`, `tests/inference/` |
| `scripts/` | `alchemy-build.sh`, `ci.sh`, `check-tree.sh`, `gen-alchemy.mjs`, `alchemy-manifest.mjs`, `tsrs-ir.mjs`, `gen-env.mjs`, `abi.mjs`, `check-extern-abi.mjs`, `gen-dts.mjs`, `pack-sdk.sh`, `TRANSLATOR.md` |
| `BUILD.md`, `README.md` | Build/generate cookbook and human introduction |

## Invariants

- **Generated bindings**: Stubs live in the `generated/` submodule (`opraying/mbt-generated`, branch `alchemy`) and are linked as tracked `<Pkg>/*.generated.mbt` symlinks. Never edit generated files by hand; after regenerating, commit inside `generated/` and bump the submodule pointer.
- **No generated TypeScript or JavaScript, ever**: `check-tree.sh` and `ci.sh` fail on any stray `.ts`/`.js`/`.mts`/`.cjs` outside `examples/module/consumer.ts`. Core (`Alchemy`, `Engine`, `State::in_memory`, `examples/app`) stays neutral-bundle pure (zero static `node:*`/`bun:*`/`@alchemy.run/sigil` imports).
- **Typed `Input<T>` & `Output` representation (`Alchemy/input.mbt`)**: Resource props accept `&@Alchemy.*Input`; `Output[T, _]` resolves to the **MoonBit** representation of `T` (verify via compiled JS, never guess).
- **Handles, `#module`, environments & errors**: Handles are `#external` (`@ffi.Js` never appears in public `*.mbti`); `#module` is only for callable functions (constant ESM exports and `@alchemy.run/*` use dynamic `import()`). Generated calls run under `Effect.try`/`Effect.tryPromise` so failures decode into `AlchemyError`; environments are bounded generics (`scripts/gen-env.mjs`).
- **ESM import & bundler hygiene (bundled + direct Node/Bun)**: Bind callable functions from required core `effect/*` subpaths (e.g. `effect/Effect.runPromise` in Worker runtimes) with static `#module("<subpath>")` named imports so both edge/browser bundlers (Rolldown/Vite/esbuild tree-shaking) and direct unbundled Node/Bun avoid pinning full `effect/*` namespaces or cold-start `import()` overhead. Reserve dynamic `import()` strictly for optional/provider peer deps (`@alchemy.run/*`, `cloudflare:workers`) and non-callable constant exports (`alchemy/*` service tags & layers). Keep shared `internal/ffi` caches lazy (`Ref[T?] = { val: None }`).
- **JS ABI rules (`scripts/abi.mjs`, `check-extern-abi.mjs`)**: Never pass `Array`, `Map`, `Json`, tuples, `Result`, `Bool?`, `Double?`, `Int64?`, or `#external?` directly across `extern "js"`.
- **Local registry builds**: Resolve `opraying/effect` via the git index (`MOON_HOME=.../local-registry/moon-home`, `MOON_REGISTRY_API` unset).
- **Single-process checking & loop bans**: Always run `./scripts/alchemy-build.sh check` (one `moon check --deny-warn --target js`). Never loop `for p in ...; moon check "$p"` or `generate "$p"`, never `rm -rf _build` first, and never run `ci.sh` per file save.
- **No machine-local paths or credentials**: Resolve tools via `PATH`, `MOON_HOME`, `API_BASELINE_DIR`, and `HERMESC`.

## Forced Recipes

| # | Situation | Command (from repo root) | Forbidden substitutes |
| --- | --- | --- | --- |
| R1 | Regenerate one package after generator/manifest edit | `./scripts/alchemy-build.sh generate <Pkg> --with-deps` then `./scripts/alchemy-build.sh check` | `for p in ...; generate $p`; `ci.sh` |
| R2 | Regenerate all generated bindings | `./scripts/alchemy-build.sh generate` then `./scripts/alchemy-build.sh check` | deleting `_build/tsrs-ir.json` first |
| R3 | Whole-module 0-warning check after `.mbt` edit | `./scripts/alchemy-build.sh check` | per-package `moon check` loop |
| R4 | Runtime tests (debug and release) | `./scripts/alchemy-build.sh test` / `./scripts/alchemy-build.sh test --release` | — |
| R5 | Tree, ABI, ref-default, inference & parity invariants | `./scripts/check-tree.sh` + `./scripts/alchemy-build.sh extern-abi` + `runtime-exports` + `ref-defaults` + `inference` + `parity --check` | skipping `--check` |
| R6 | Full CI gate (**once** at end) | `./scripts/ci.sh` | running `ci.sh` per save |
| R7 | Consumer SDK tarball & workspace consumer smoke | `./scripts/alchemy-build.sh pack --check` and `./scripts/test-sdk-consumer.sh` | packing without `--check` |
| R14 | Force regeneration bypassing `_build/tsrs-ir/*.json` | `./scripts/alchemy-build.sh generate --force` | `rm -rf _build` |
| R15 | Refresh one upstream package | `./scripts/alchemy-build.sh generate <Pkg>` | full `gen-alchemy` run |

## Guardrails

- **Write-if-changed**: `gen-alchemy.mjs` compares formatted `.mbt` text, writes into `generated/<Pkg>/` only on change, and preserves `<Pkg>/*.generated.mbt` symlinks so warm `moon check` stays incremental.
- **moonfmt is canonical**: `alchemy-build.sh generate` ends with `scripts/check-fmt.sh write`, so `generated/**/*.generated.mbt` and every `moon.pkg` it rewrites are moonfmt output; `check-fmt.sh` (CI step 1d2) checks them too.
- **Sharded IR cache**: `tsrs-ir.mjs` caches per-shard JSON in `_build/tsrs-ir/<shard>.json`; pass `--force` (`R14`) rather than deleting `_build/`.
- **Regression check**: After modifying build/generator scripts, run `../../mbt-platforms/verify-script-ux.sh` and `../../mbt-platforms/bench-platforms.py --only alchemy`.

## Workspace, Temp Artifacts & Release

- **Shared external workspace (`mbt-workspace`)**: Develop, check, and test this repo as a member of the shared external workspace (`source "$HOME/.cache/mbt/workspaces/core/env.sh"`, initialized via `mbt-workspace ws init`) so all 32 `opraying/*` modules and consumers share one external `_build/` + `ccache`. Do not create or commit in-repo `_build/`, `.mooncakes/`, or `moon.work` (`mbt-workspace ws hygiene` enforces zero in-repo build artifacts); committed `moon.mod` keeps registry version pins only (never `path =` or machine-local paths).
- **Project-local temp & verification artifacts (`scratchpad/`)**: Place all agent-generated temporary files, verification logs, screenshots, recordings, and one-off scripts inside this repo's gitignored & `.moonignore`d `scratchpad/` directory — **never** write to `/tmp`, `$TMPDIR`, or `$HOME`. Never import from or commit `scratchpad/`.
- **Zero-bump daily dev & milestone releases**: Do **not** manually bump `version` in `moon.mod`, edit `pub fn version()`, tag `v*`, or run `moon publish` after edits. Use Conventional Commits (`feat:`, `fix:`, `feat!:` / `BREAKING CHANGE:` for public API removals or signature changes, `docs:`/`test:`/`chore:` for non-release commits) and keep `pkg.generated.mbti` synced (`moon info`). Versioning (`0.x`: breaking → minor, feat/fix → patch), `CHANGELOG.md`, downstream `moon work sync` pins, isolated `MOON_WORK=off` registry gate + `ci package-audit`, consumer acceptance (`holt`, `verx-studio`, `design-studio`), and publishing are automated at milestones via `mbt-workspace` (`milestone plan` → `milestone run` → `milestone remote`; see `mbt-workspace/RELEASE_FLOW.md`).
