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
2. **Resource classes & typed attributes**: Each upstream `ResourceClass<R>` yields an opaque `#external pub type <Handle>`, `fqn()`, `logical_id()`, `props_json()`, one `@Alchemy.Output` getter per declared attribute decoded through `Resource::attr_*` (`String`/`Bool`/`Double`, `String?`/`Bool?`/`Double?` when optional, `Array[String]`, `Map[String, String]`, else real MoonBit `Json`), a labelled constructor with one `&@Alchemy.*Input` argument per declared prop (upstream `Input<T>`: a literal or an `Output[T, _]`; literal unions such as `StorageClass` narrow to `String` with the allowed values in the `///` doc) + `extra? : Json` for props the IR cannot see, `<ctor>_json(id, props)`, and `<ctor>_ref(id, stack?, stage?)`.
3. **Tracked environments (`scripts/gen-env.mjs`)**: resource constructors are `fn[R : <Family>.HasProviders]` (the upstream `R["Providers"]` collection key) or `fn[R : Has<Handle>Provider]` (upstream `Provider<Self>`); provider layers are `fn[RIn : <bounds>] -> Layer[Provided[ProviderOf[<Handle>]], E, RIn]`; other layers output `Provided[<Service>]`, the family `Providers` bundle, or a per-layer `<Pascal>Out` phantom with one impl per output service; effects are `fn[R : <bounds>]`. Bounds come from the upstream `RIn`/`R` union: core stack services map to `@Alchemy`/`@Effect`/`@Auth` traits, provider-family services to `Has<Name>` traits generated in the family root's `capabilities.generated.mbt` with `StackEnv[P]`/`With[A, R]` forwarders. Requirements with no MoonBit capability (runtime-side `WorkerEnvironment`, `Provider<WebsiteServer>`, free upstream generics) are left unbounded and documented `- **Environment**: unchecked`.
4. **Reserved identifier & subpath collision guards**: MoonBit reserved words (`member`, `type`, `ref`, `in`, `default`, etc.) are escaped safely; `ffi`, `resources`, `schemas`, `services` filename slugs are reserved; `mod.subpath === "."` re-exports are deduplicated against primary submodules.
5. **Write-if-changed + `moonfmt`**: Emitters format via `moonfmt -w` and skip unchanged disk writes; `--check` exits non-zero on any stale file.
## Functions, layers, and error channels

- Functions decode their success value with the IR's `retMbtKind` (`String`, `String?`, `Bool`, `Bool?`, `Double`, `Double?`, `Array[String]`, `Map[String, String]`, `Unit`, else `Json`) and fail with `@Alchemy.AlchemyError` (the call runs under `Effect.try`/`Effect.tryPromise`).
- Layers whose upstream error channel is `never` are `@Effect.Layer[_, @Effect.NoError, _]`.
- Upstream requirements (`Layer<_, _, RIn>` / `Effect<_, _, R>`) are documented as `- **Requires**:` and the full type as `- **TS Signature**:`, and tracked as trait bounds (item 3). `ConfiguredStack::create` takes `providers : Layer[P, _, StackServices]` and a program in `StackEnv[P]`; a provider layer that needs family services is closed with `@Alchemy.provide_deps(provider, deps)` (environment `With[A, StackServices]`).