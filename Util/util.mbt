/// - **Overlay**: Deterministic hashing, JSON normalization, dedent, camelCase conversion, and `PlatformServices` over `alchemy/Util`.

///|
#module("alchemy/Util/dedent")
extern "js" fn ffi_dedent(text : String) -> String = "dedent"

///|
#module("alchemy/Util/stable")
extern "js" fn ffi_stable_stringify(value : @ffi.Js) -> String = "stableStringify"

///|
#module("alchemy/Util/stable")
extern "js" fn ffi_normalize_nulls(value : @ffi.Js) -> @ffi.Js = "normalizeNulls"

///|
#module("alchemy/Util/camel")
extern "js" fn ffi_camel_case_key(key : String) -> String = "camelCaseKey"

///|
#module("alchemy/Util/sha256")
extern "js" fn ffi_sha256(text : String) -> @ffi.Js = "sha256"

///|
#module("alchemy/Util/sha256")
extern "js" fn ffi_sha256_object(obj : @ffi.Js) -> @ffi.Js = "sha256Object"

///|
#module("alchemy/Util/sha256")
extern "js" fn ffi_hash_input(v : @ffi.Js) -> @ffi.Js = "hashInput"

///|
extern "js" fn ffi_platform_services_promise() -> () -> @ffi.Js =
  #| () => import("alchemy/Util/PlatformServices").then((m) => m.PlatformServices)

///|
/// Strip shared leading indentation from a multiline template string.
///
/// - **Upstream**: `alchemy/Util.dedent`
pub fn dedent(text : String) -> String {
  ffi_dedent(text)
}

///|
/// Convert a `snake_case` key to `camelCase`.
///
/// - **Upstream**: `alchemy/Util.camelCaseKey`
pub fn camel_case_key(key : String) -> String {
  ffi_camel_case_key(key)
}

///|
/// Deterministically serialize `Json` with sorted keys and stripped `null`s.
///
/// - **Upstream**: `alchemy/Util.stableStringify`
pub fn stable_stringify(value : Json) -> String {
  ffi_stable_stringify(@ffi.ffi_json_to_js(value))
}

///|
/// Recursively remove `null` properties from `Json` matching Alchemy's diff normalization.
///
/// - **Upstream**: `alchemy/Util.normalizeNulls`
pub fn normalize_nulls(value : Json) -> Json {
  @ffi.ffi_js_to_json(ffi_normalize_nulls(@ffi.ffi_json_to_js(value)))
}

///|
/// Compute the lowercase hex SHA-256 digest of a UTF-8 string.
///
/// - **Upstream**: `alchemy/Util.sha256`
pub fn[R] sha256(text : String) -> @Effect.Effect[String, @Effect.NoError, R] {
  @Effect.unsafe_from_js(ffi_sha256(text))
}

///|
/// Compute the key-order-independent SHA-256 hex digest of a JSON object.
///
/// - **Upstream**: `alchemy/Util.sha256Object`
pub fn[R] sha256_json(
  value : Json,
) -> @Effect.Effect[String, @Effect.NoError, R] {
  @Effect.unsafe_from_js(ffi_sha256_object(@ffi.ffi_json_to_js(value)))
}

///|
/// Compute the SHA-256 digest of raw input JSON (`alchemy/Util.hashInput`).
///
/// - **Upstream**: `alchemy/Util.hashInput`
pub fn[R] hash_input(
  value : Json,
) -> @Effect.Effect[String, @Effect.NoError, R] {
  @Effect.unsafe_from_js(ffi_hash_input(@ffi.ffi_json_to_js(value)))
}

///|
/// Lazily load `PlatformServices` (`@effect/platform-node` or `@effect/platform-bun` + WebCrypto).
///
/// - **Upstream**: `alchemy/Util/PlatformServices.PlatformServices`
pub fn[E, RIn] platform_services() -> @Effect.Layer[@Effect.NoEnv, E, RIn] {
  @Effect.Layer::unsafe_from_promise(ffi_platform_services_promise())
}
