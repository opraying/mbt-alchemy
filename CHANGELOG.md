# Changelog

## [0.8.2] - 2026-12-12

_Changes since `35283ed4724f716825fe08cc7c01d6da3002e216`_

### Bug Fixes

- fix(package): ship only packages and standard docs (#2) (`e206322`)

## [0.8.1] - 2026-12-12

_Changes since `5d46cb1e50b2633d5ed59132a4b019872f544a18`_

### Features

- feat(cloudflare,bundle): add fluent WorkerEnv builder, CfWorkerEnv DO/Assets helpers, DO router class factory, and Bundle pure option (v0.8.1) (`e68d507`)

### Performance & Refactors

- perf(cloudflare): use static #module for Effect.runPromise in worker runtime (`f4a623a`)

### Other Changes

- ci: source the local registry env.sh when present (`bbf5526`)
- build: moonfmt output is canonical for generated code (`91f64a1`)
- chore: bump opraying/effect to latest local version (`f7fa0f8`)
- docs: unify AGENTS.md to standard mbt-* template (`4cdbf74`)
- docs: add Hand-written sources map to README (`ed9616d`)
- chore: manage generated bindings via mbt-generated submodule and tracked symlinks (`8daecfa`)
- docs: rewrite the README around scripts, design, and an example (`0fe0205`)

## 0.8.1 — 2026-11-30

- **Added**:
  - Fluent typed `Cloudflare.WorkerEnv` builder (`WorkerEnv::make`, `d1`, `kv`, `durable_object`, `durable_object_sqlite`, `var_`, `secret`, `binding`) implementing `@Alchemy.JsonInput` for `workers_worker(..., env=...)`.
  - `Cloudflare.CfWorkerEnv::fetch_assets` (with automatic MIME normalization for local `workerd` `disk` services), `CfWorkerEnv::fetch_durable_object_by_name` (with optional `rewrite_pathname`), generic `install_cf_durable_object_router_class`, and `install_cf_worker_ready`.
  - First-class `pure? : Bool` option on `Bundle.build` (controlling Alchemy's `annotate-pure` plugin).
- **Changed**:
  - Upgraded `opraying/effect` dependency to `0.7.2`.

## 0.8.0 — 2026-11-30

- **Breaking**:
  - Re-release of `0.7.1` under a minor version. `0.7.1` moved `opraying/effect` from `0.6.0` to `0.7.0` in a patch release; `opraying/effect@0.7.0` renames the remaining companion constructors (`*_make` -> `Xxx::make`, see its changelog), so a consumer that calls them has to migrate. The public API and the code of `opraying/alchemy` are identical to `0.7.1`.

## 0.7.1 — 2026-11-29

- **Superseded by `0.8.0`**: this patch release moves `opraying/effect` from `0.6.0` to `0.7.0`, which is a breaking change for consumers (see `0.8.0`). Use `0.8.0`, or stay on `0.7.0` to keep `opraying/effect@0.6.0`.
- **Fixed**:
  - Updated `opraying/effect` dependency to `0.7.0`, bringing source-level `UpstreamError` normalization to `@Async.from_async` (`Async/async.mbt` delegates directly to `@effect_async.from_async`).
- **Changed**:
  - Aligned `scripts/test-sdk-consumer.sh` with `opraying/effect@0.7.0`.

## 0.7.0 — 2026-11-29

- **Breaking**:
  - Promoted `@Engine.plan_make` to static companion method `@Engine.Plan::make` (`Engine/engine.mbt`).
- **Changed**:
  - Upgraded `opraying/effect` dependency to `0.6.0`.
  - Enforced non-skippable `check-callability.mjs` CI gate in `scripts/ci.sh` unless `SKIP_CALLABILITY=1`.

## 0.6.0 — 2026-11-29

- **Breaking**:
  - Renamed `CfWorkerEnv::raw_binding` to `CfWorkerEnv::unsafe_raw_binding` (`Cloudflare/worker_runtime.mbt`) to accurately mark unchecked generic binding casts.
  - Hardened Cloudflare Worker fetch error responses: unhandled rejections/defects are logged server-side via `console.error` and return sanitized `{"error":"Internal Server Error"}` (status 500) instead of leaking internal exception messages to HTTP clients.
  - Updated `CfWorkerFetchHandler::dispatch` to accept optional `ctx? : CfExecutionContext`.
- **Added**:
  - Full Worker entrypoint & lifecycle handles in `Cloudflare/worker_runtime.mbt`: `CfExecutionContext` (`wait_until`, `pass_through_on_exception`), `CfScheduledController` (`cron`, `scheduled_time`, `no_retry`), `CfMessageBatch` (`queue`, `messages`, `ack_all`, `retry_all`), `CfQueueMessage` (`id`, `timestamp`, `body`, `attempts`, `ack`, `retry`), `CfWorkerResponse::set_cookies`, and `make_cf_worker_module(on_fetch~, on_scheduled?, on_queue?)`.
- **Fixed**:
  - `ffi_cf_resp_make` now uses `Headers.append` for non-`Content-Type` headers so repeated headers such as multiple `Set-Cookie` headers are preserved instead of overwritten.
- **Changed**:
  - Upgraded `opraying/effect` dependency to `0.5.0`.

## 0.5.0 — 2026-11-29

- **Breaking**:
  - Classified and removed 236 broken raw JS callback-taking exports across `@alchemy.run/*` provider bindings (`callback_fn`), eliminating uncallable raw JS function boundaries.
- **IR & Generator (`scripts/tsrs-ir.mjs`, `scripts/gen-alchemy.mjs`)**:
  - Promote `Platform<Resource, ...>` exports (resolving `Props`, `Attributes`, and `Providers` via `Provider` / call overload) from broken 0-arg functions into typed `kind: "resource"` bindings with full props, attributes, and `.ref`.
  - Filter JS callback parameters: classify required-callback exports as `callback_fn` instead of emitting broken `Json` wrappers, and pass `undefined` for optional callback slots without shifting positional JS arguments.
- **`Alchemy/`**: Add `ProviderCollection::empty()`, `stack_env()`, and `with_env()` (`0` uncallable public signatures across the ecosystem).
- **`Cloudflare/`**: Add `Cloudflare/worker_runtime.mbt` runtime overlay (`CfWorkerRequest`, `CfWorkerResponse`, `CfWorkerEnv`, `CfWorkerFetchHandler`, `make_cf_fetch_handler`, `install_cf_worker_export`) for writing typed Effect-backed Cloudflare Workers compiled to MoonBit JS.

## 0.4.2 — 2026-11-29

- **Upgrade `opraying/effect` to `0.4.4`** (and `scripts/test-sdk-consumer.sh`), regenerating all 56 `@alchemy.run/*` provider packages on `effect@4.1.7`.

## 0.4.1 — 2026-11-29

- Aligned `opraying/effect` dependency to `0.4.3` and npm `effect` / `@effect/*` to `4.1.7`.

## 0.4.0

- Async runtime moved from the standalone `moonbitlang/async@0.22.10` module to the standard library's `moonbitlang/core/async` (drop the module dep, acknowledge it via `allow-experimental-packages`; `gen-alchemy.mjs`, `check-tree.sh` and `test-sdk-consumer.sh` updated accordingly). `moonbitlang/async` is no longer downloaded.
- Upgrade `opraying/effect` dependency from `0.3.13` to `0.4.0` (which itself no longer depends on `moonbitlang/async`), including `scripts/test-sdk-consumer.sh`. No source changes were needed and the public API is unchanged vs 0.3.1 (`scripts/api-snapshot.sh diff`: no breaking API changes).
- Fix the stale `scripts/test-sdk-consumer.sh` demo for the 0.3.0 env-typed API (`StackEnv[Provided[ProviderOf[Json]]]` program, inline `state=@State.in_memory()`, environment-annotated GitHub provider layer).

## 0.3.1

- **Breaking**: Change `@Interop.error_tag` `fields~` parameter from `Array[String]` to `ArrayView[String]` (eliminating the final `array_in` idiom ratchet item: `1 -> 0` in `scripts/idiom-ratchet.json`).
- Upgrade `opraying/effect` dependency from `0.3.10` to `0.3.13` (including `scripts/test-sdk-consumer.sh`).
- Expand core `alchemy/*` typed bindings and blackbox tests across:
  - `Alchemy`: `fqn_separator`, `encode_fqn`, `decode_fqn`, `parse_fqn`, `namespace_to_path`, `namespace_from_path`, `has_outputs`, `Output::as_type`, `Output::evaluate_available_json`, `deep_equal_json_with`, `dedupe_bindings_json`, `diff_bindings_json`, `stamped_mode`, `Tags` helpers (`strip_internal_tags`, `has_tags`, `create_tags_list_json`, `diff_tags_json`, `create_internal_tags`, `has_alchemy_tags`), `generate_instance_id`, and lazy `Random`/`KeyPair` built-in resources and providers.
  - `Engine`: `AlchemyPhase`, `alchemy_phase`, `is_alchemy_dev`, and `apply_and_render`.
  - `State`: `in_memory_service`, `local_state_service`, `sync_state`, `ExportedResource`, `export_state`, `all_stages`, `list_state`, `StateEntry`, `read_state`, `delete_state`, `StateService::get_replaced_resources`, `is_action_state`, and `is_resource_state`.
  - `Secrets`: `log_loaded_keys`.
  - `Auth`: `config_file_path`, `profile_state_stores_dir_path`, `credentials_file_path`, `refresh_hint`, `reconfigure_hint`, `validate_profile_name`, `get_env`, `get_env_required`, and `ProfileStore`/`CredentialsStore` management methods.
  - `Bundle`: `has_output_location`, `output_directory`, `BundleFile::content_bytes`, `default_pure_packages`, and `package_name_from_id`.
  - `Command`: `extract_url`.
  - `Dns`: `is_hostname_target`, `address_records`, `DnsAdapter::bind`, and `DnsAdapter::alias_set`.
  - `Util`: `to_camel_case_json`, `strip_null_fields_json`, `stable_value`, `records_equal`, `subset_differs`, `array_equals_unordered`, `bytes_to_base64`, `base64_to_bytes`, `canonical_cidr`, `is_path_within`, `md5`, `md5_bytes`, and `Redaction` helpers.
- Fix `scripts/infer-env.mjs` to emit `with fn <method>(self)` and format touched files with `moonfmt -w` so `check-infer-env` passes cleanly.

## 0.3.0

- **Environments are type-checked (no more `Provided[StackSpec]` / `NoEnv` placeholders).** Generated resources, provider layers, layers and effects carry the upstream requirement set as trait bounds; stacks pin them. Deploying a Cloudflare resource with an AWS provider bundle, passing a provider layer whose family services (`Credentials`, `CloudflareEnvironment`, …) nobody supplies, or forgetting the state store is now a compile error (4018/4014) instead of a runtime "service not found".
- **`ConfiguredStack::create(name, providers~ : Layer[P, _, StackServices], state~ : Layer[S, _, StackServices], program : Effect[A, E, StackEnv[P]])`**. `create_with_env` remains as the unchecked escape hatch.
- New in `@Alchemy` (`env.mbt`): `StackServices`, `StackEnv[P]`, `StackProgram[A, P]`, `ProviderOf[T]`, `With[A, R]` + `provide_deps(provider, deps)`, `capability(proof)` for user environment structs (multi-family stacks), `HasInteraction`.
- Per-family `capabilities.generated.mbt`: `Providers` bundle type + `HasProviders`, one `Has<Service>` trait per family service, `Providers::unsafe_from_layer` for test doubles.
- `ProviderTag::succeed` / `succeed_json` / `effect` output `Provided[ProviderOf[A]]` and are generic in `RIn`; `@State.in_memory` / `local_state` are generic in `RIn`.
- **Output combinators**: `Output::zip`, `Output::zip_with`, `Output::concat`, and `a + b` (`Add`) on outputs.
- **Fix**: `Output::all` called upstream `all()` with no arguments and died at evaluation time; it now nests pairwise `all(a, b)` (upstream edges preserved).
- Inference matrix: cases 55–60 (bundle ok, wrong family 4018, lone provider 4018, `provide_deps` ok/partial 4018, generic program over `HasProviders`); `// import: <Pkg>` lets a case pull generated packages.
- Source-breaking vs 0.2.0 (environment types of every generated API changed): release as 0.3.0.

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

