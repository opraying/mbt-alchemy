# Translator & Generator Contract (`scripts/`)

`scripts/gen-alchemy.mjs` (backed by `scripts/tsrs-ir.mjs`, `scripts/alchemy-manifest.mjs`, and `scripts/abi.mjs`) generates all 56 `@alchemy.run/*` provider packages of `opraying/alchemy`, complemented by focused user-code derivers: `scripts/gen-resource.mjs`, `scripts/gen-schema.mjs`, `scripts/gen-service.mjs`, and `scripts/gen-dts.mjs`.

## Source of truth

| Concern | File / Input |
| --- | --- |
| Upstream Alchemy v2 & `@alchemy.run/*` types | `node_modules/alchemy/lib/**/*.d.ts` + `node_modules/@alchemy.run/*/lib/**/*.d.ts` |
| Sharded `tsrs` semantic IR extractor | `scripts/tsrs-ir.mjs` -> per-shard `_build/tsrs-ir/<shard>.json` + merged `_build/tsrs-ir.json` |
| 68-package topology (`12 core + 56 generated`) | `scripts/alchemy-manifest.mjs` |
| Shared JS ABI rules & static linter | `scripts/abi.mjs` + `scripts/check-extern-abi.mjs` + `internal/ffi/ffi.mbt` |
| Ecosystem binding emitter | `scripts/gen-alchemy.mjs` -> `<Pkg>/{ffi,<mod>}.generated.mbt` |
| User resource/schema/service/TS derivers | `scripts/gen-resource.mjs`, `gen-schema.mjs`, `gen-service.mjs`, `gen-dts.mjs` |

## Codegen & ABI Guarantees

1. **Lazy ESM imports everywhere in generated packages**: Each referenced upstream subpath gets ONE zero-arg loader `extern "js" fn ffi_mod_<n>() -> @ffi.Js = #| () => import("<importSpec>")`, preserving neutral bundle tree-shaking and eliminating eager host-API/peer-dep imports.
2. **Resource classes & typed attributes**: Each upstream `ResourceClass<R>` yields an opaque `#external pub type <Handle>`, `fqn()`, `logical_id()`, `props_json()`, up to 12 scalar/Json `@Alchemy.Output` attribute getters, a typed labelled constructor + `extra? : Json`, `<ctor>_json(id, props)`, and `<ctor>_ref(id, stack?, stage?)`.
3. **Zero unconstrained polymorphism (`[0013]`)**: Generated resource Effects return `Effect[<Handle>, @Effect.NoError, @Effect.Provided[@Alchemy.StackSpec]]`, bindings return `Effect[Json, @Alchemy.AlchemyError, @Effect.Provided[@Alchemy.StackSpec]]`, and Layers return `Layer[@Effect.NoEnv, @Alchemy.AlchemyError, @Effect.NoEnv]`.
4. **Reserved identifier & subpath collision guards**: MoonBit reserved words (`member`, `type`, `ref`, `in`, `default`, etc.) are escaped safely; `ffi`, `resources`, `schemas`, `services` filename slugs are reserved; `mod.subpath === "."` re-exports are deduplicated against primary submodules.
5. **Write-if-changed + `moonfmt`**: Emitters format via `moonfmt -w` and skip unchanged disk writes; `--check` exits non-zero on any stale file.
