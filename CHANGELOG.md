# Changelog

## 0.2.0

- **Typed `Input<T>` props**: every generated resource prop takes an `&@Alchemy.{String,Bool,Number,StringList,StringMap,Json}Input` trait object, so literals and `Output[T, _]` values from other resources both coerce implicitly (resource wiring was previously impossible in the typed API).
- **Output representation contract** (`Alchemy/input.mbt`): `Output[T, _]` resolves to the MoonBit representation of `T`. Attribute getters decode: optional attributes are `Output[String?|Bool?|Double?, _]`, `string[]`/`Record<string,string>` attributes are `Output[Array[String]]`/`Output[Map[String, String]]`, structured attributes are `Output[Json]` holding real MoonBit `Json` (previously a raw JS object mistyped as `Json`).
- **Typed function results**: generated functions decode their success value (`String`, `String?`, `Bool`, `Double`, `Array[String]`, `Map[String, String]`, `Unit`) instead of returning `Json` for everything.
- **Exact layer error channels**: upstream `Layer<_, never, _>` is `@Effect.Layer[_, @Effect.NoError, _]`.
- Generated docs carry `- **TS Signature**:` (as in `opraying/effect`) and `- **Requires**:` (upstream Effect services a layer/effect needs at run time).
- Generated `*.generated.mbt` bindings are no longer tracked in git (policy of `opraying/js`/`linux`/`jni`); `ci.sh` regenerates on a cold checkout and `.moonignore` ships them.

- Generator: no more silent truncation. Resource constructors take every declared prop (previously at most 10), resources get a getter for every declared attribute (previously 12), and functions/layer functions take every parameter (previously the 7th+ were dropped and never passed upstream).
- IR: aliased string/number/boolean literal unions (`StorageClass`, `Jurisdiction`, `Location`, ...) resolve through the checker and narrow from `Json` to `String`/`Double`/`Bool`; allowed literals and full first-paragraph docs are emitted as per-parameter `///` docs.
- Public `Array[String]` inputs are now `ArrayView[String]` (`Array` coerces at call sites); idiom ratchet `mbti_array_input_fns` 393 -> 1.
- Removed 17 `CloudflareRuntime.*_index_d_exports` functions: bundler namespace artifacts with no runtime export (they always failed).
- Runtime: generated functions now run the upstream call under `Effect.try`/`Effect.tryPromise`, so a rejected Promise or synchronous throw is a typed `AlchemyError` instead of a defect (`Effect.promise` turned every upstream API failure into `Die`).
- New gate `./scripts/alchemy-build.sh runtime-exports` (also in `ci.sh`): imports every upstream module a generated binding loads and checks all 17,250 call sites resolve to an export of the expected shape.
- Source-breaking vs 0.1.0 for callers that passed `Json` to props now typed `String`/`Bool`/`Double`: release as 0.2.0.

## 0.1.0

- Initial release of `opraying/alchemy`:
  - 12 handwritten core foundation packages (`internal/ffi`, `Alchemy`, `Async`, `Auth`, `Bundle`, `Command`, `Dns`, `Engine`, `Interop`, `Secrets`, `State`, `Util`) built directly on `opraying/effect@0.3.10`.
  - 56 sharded `tsrs`-generated packages covering all 37 published `@alchemy.run/*` packages (excluding `@alchemy.run/sigil`): 2,566 resource declarations, 3,660 capability bindings, and 42,937 MoonBit bindings with 0 extern ABI violations.
  - `gen-resource.mjs`, `gen-schema.mjs`, `gen-service.mjs`, `gen-dts.mjs`, `infer-env.mjs`, neutral IIFE `check-bundle.mjs`, type-inference matrix, and full SDK tarball packaging/verification.