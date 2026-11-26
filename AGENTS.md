# alchemy (`mbt-alchemy`)

Alchemy v2 (`alchemy@2.0.0-beta.87` + 37 `@alchemy.run/*` packages) for MoonBit: `opraying/alchemy`, built directly on `opraying/effect`. MoonBit compiles **to JS**; an `@Alchemy.ConfiguredStack[A]`, `@Alchemy.Resource[A]`, or `@Alchemy.Output[A, Req]` is the JavaScript Alchemy object itself with phantom type parameters. There is no second runtime and no generated `.ts`/`.js` glue.

Sibling conventions follow `mbt-effect` / `mbt-js` / `mbt-objc2`.

## Layout

| Path | Role |
| --- | --- |
| `internal/ffi/ffi.mbt` | Shared `extern "js"` helpers (module-private to `opraying/alchemy`), JS/Json/Map codecs, lazy `import()` promise/effect bridges (`ffi_lazy_*`) |
| `Alchemy/` | `error.mbt` (`AlchemyError`, `tag`, `decode_alchemy_error`), `context.mbt` (`Stage`, `AlchemyContext`, `NamespaceNode`, `ResourceContext`, `Artifacts`, `scoped`), `output.mbt` (`Output`, `stack_ref`, `evaluate_json`), `diff.mbt` (`DiffAction`), `policies.mbt` (`RemovalMode`, `AdoptPolicy`, `renamed_id`, `remote`), `physical_name.mbt`, `events.mbt`, `binding.mbt` (`BindingService`), `action.mbt`, `resource.mbt`, `provider.mbt`, `stack.mbt` (`ConfiguredStack`) |
| `State/`, `Engine/`, `Secrets/`, `Auth/` | `State` (`in_memory()`, lazy `local_state()`), `Engine` (`plan_make`, `apply`, `deploy`, `destroy`, `drift_detect`, `drift_repair`), `Secrets` (`process_env`, `dot_env`), `Auth` (lazy profile/credential stores) |
| `Bundle/`, `Command/`, `Dns/`, `Util/` | `Bundle`, `Command`, `Dns`, `Util` (`dedent`, `sha256`, `stable_stringify`, lazy `platform_services`) |
| `Async/`, `Interop/` | `Async` (`wait`, `spawn_main`: **only** library package importing `moonbitlang/async` / `opraying/effect/Async`); `Interop` (reuses `opraying/effect/Interop` + `is_resource` / `is_output` / `is_action`) |
| `Cloudflare*/`, `Aws*/`, `Gcp*/`, `Acme/`..`Turso/` | 56 generated provider packages (2,566 resources, 3,660 bindings, 42k+ MoonBit decls) via `scripts/tsrs-ir.mjs` + `scripts/gen-alchemy.mjs` |
| `examples/` | `app/` (pure neutral IIFE), `cloud-stack/`, `combinators/`, `module/` (`dist/stack.{js,d.ts}` + `consumer.ts`) |
| `tests/` | `resource_derive/`, `schema_derive/`, `service_derive/`, `infer-env/`, `inference/` (45+ cases) |
| `scripts/` | `alchemy-build.sh`, `ci.sh`, `check-tree.sh`, `pack-sdk.sh`, `test-sdk-consumer.sh`, `new-app.sh`, `api-snapshot.sh`, `abi.mjs`, `check-extern-abi.mjs`, `alchemy-manifest.mjs`, `tsrs-ir.mjs`, `gen-alchemy.mjs`, `gen-resource.mjs`, `gen-schema.mjs`, `gen-service.mjs`, `gen-dts.mjs`, `infer-env.mjs`, `check-*.mjs`, `stamp-handwritten-docs.mjs`, `TRANSLATOR.md` |

## Invariants

- **Generated bindings are not tracked.** `**/*.generated.mbt` is git-ignored (policy shared with `opraying/js`, `opraying/linux`, `opraying/jni`); `./scripts/alchemy-build.sh generate` recreates them and `.moonignore` ships them. Never commit them; review public API changes through `scripts/api-snapshot.sh` against `mbt-platforms/api-baselines/alchemy/<version>`.
- **Typed `Input<T>` props and the Output representation contract** (`Alchemy/input.mbt`): every resource prop takes an `&@Alchemy.*Input` trait object, so a literal and an `Output[T, _]` both coerce. An `Output[T, _]` always resolves to the **MoonBit** representation of `T` (a MoonBit `Array` is `{ buf, len }`, `Json` is a tagged enum, `Bool?` uses `-1`): attribute getters decode via `Resource::attr_*`, `*Input` impls encode back. Verify representation questions by reading the compiled JS (`_build/js/debug/...`), not by guessing.

- **No generated TypeScript or JavaScript, ever.** `check-tree.sh` and `ci.sh` fail on any stray `.ts`/`.js`/`.mts`/`.cjs` outside `examples/module/consumer.ts`.
- **Neutral / Hermes IIFE Purity in Core**: `Alchemy`, `Engine`, `State::in_memory`, and `examples/app` contain zero static `node:*`, `bun:*`, or `@alchemy.run/sigil` imports (`check-bundle.mjs` enforces IIFE buildability with `platform: "neutral"`).
- **Handles are `#external` types**; `@ffi.Js` never appears in any public `*.mbti`.
- **`#module` is only for callable functions; dynamic `import()` is mandatory for constant ESM exports (`Layer`, `Host`, `CurrentStack`) and generated `@alchemy.run/*` modules.**
- **Environments are tracked, errors are concrete.** Generated APIs fail with `AlchemyError`/`NoError`; their environment is a bounded generic (`fn[R : @Cloudflare.HasProviders]`, `fn[RIn : HasCredentials + @Http.HasHttpClient + …]`) derived from the upstream `R`/`RIn` (`scripts/gen-env.mjs`). Stacks pin it: `providers`/`state` layers run in `@Alchemy.StackServices`, the program in `@Alchemy.StackEnv[P]` where `P` is the providers layer's output. A requirement with no MoonBit capability is documented as `- **Environment**: unchecked` instead of being guessed. Tests and examples that build a layer or effect without passing it to a stack must annotate its environment (an unpinned generic defaults to `Unit` → 4018).
- **JS ABI rules (`scripts/abi.mjs`, enforced by `scripts/check-extern-abi.mjs`)**: never pass MoonBit `Array`, `Map`, `Json`, tuples, `Result`, `Bool?`, `Double?`, `Int64?`, or `#external?` directly across `extern "js"`.
- **Generated calls fail typed, not as defects**: `ffi_lazy_fn_call` loads the module under `Effect.promise` (missing package = defect) but runs the export under `Effect.try`/`Effect.tryPromise`, so upstream failures decode into `AlchemyError`. Never wrap an upstream *call* in `Effect.promise`.
- **Local registry builds**: resolve `opraying/effect` through the git index (`MOON_HOME=…/local-registry/moon-home` with `MOON_REGISTRY_API` **unset**); `MOON_REGISTRY_API=1` drops transitive deps and fails with "moonbitlang/async … not imported by opraying/effect".
- **Single-process checking & generation**: `alchemy-build.sh check` executes ONE `moon check --deny-warn --target js`; never loop `moon check` package-by-package.
- **No machine-local paths or credentials**: tools are discovered via `PATH` and environment variables (`MOON_HOME`, `API_BASELINE_DIR`, `HERMESC`).

## Forced recipes

| # | Situation | Command (from repo root) | Forbidden substitutes |
| --- | --- | --- | --- |
| R1 | Regenerate one package after generator/manifest edit | `./scripts/alchemy-build.sh generate <Pkg> --with-deps` then `./scripts/alchemy-build.sh check` | `for p in …; generate $p`; `ci.sh` |
| R2 | Regenerate all generated bindings (untracked; required after a fresh clone) | `./scripts/alchemy-build.sh generate` then `./scripts/alchemy-build.sh check` | deleting `_build/tsrs-ir.json` first |
| R3 | Whole-module 0-warning check after any `.mbt` edit | `./scripts/alchemy-build.sh check` | per-package `moon check` loop |
| R4 | Runtime tests (debug and release) | `./scripts/alchemy-build.sh test` / `./scripts/alchemy-build.sh test --release` | — |
| R5 | Tree, ABI, ref-default, inference & parity invariants | `./scripts/check-tree.sh` + `./scripts/alchemy-build.sh extern-abi` + `runtime-exports` + `ref-defaults` + `inference` + `parity --check` | skipping `--check` |
| R6 | Full CI gate (**once** at end) | `./scripts/ci.sh` | running `ci.sh` per file save |
| R7 | Consumer SDK tarball & workspace consumer smoke | `./scripts/alchemy-build.sh pack --check` and `./scripts/test-sdk-consumer.sh` | packing without `--check` |
| R14 | Force regeneration bypassing `_build/tsrs-ir/*.json` | `./scripts/alchemy-build.sh generate --force` | `rm -rf _build` |
| R15 | Refresh `/// @resource`, `/// @schema`, or `/// @service`/`/// @env` derived files | `./scripts/alchemy-build.sh gen-resource <dir>` / `gen-schema <dir>` / `gen-service <dir>` | full `gen-alchemy` run |

## Emitter & performance guardrails

- **Write-if-changed**: `gen-alchemy.mjs`, `gen-resource.mjs`, `gen-schema.mjs`, and `gen-service.mjs` compare formatted `.mbt` text against existing files and skip unchanged writes so warm `moon check` stays incremental.
- **Sharded IR cache**: `tsrs-ir.mjs` caches per-shard JSON in `_build/tsrs-ir/<shard>.json`; pass `--force` (`R14`) rather than deleting `_build/`.
- **Regression check**: After modifying build/generator scripts, run `../../mbt-platforms/verify-script-ux.sh` and `../../mbt-platforms/bench-platforms.py --only alchemy`.
