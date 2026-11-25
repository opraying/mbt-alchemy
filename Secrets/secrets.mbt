/// - **Overlay**: Pluggable stack secrets layers (`ProcessEnv`, `DotEnv`) over `alchemy/Secrets`.

///|
/// Opaque secrets entry produced by `process_env` or `dot_env`.
#external
pub type SecretsEntry

///|
#module("alchemy/Secrets")
extern "js" fn ffi_process_env(opts : @ffi.Js) -> @ffi.Js = "ProcessEnv"

///|
#module("alchemy/Secrets")
extern "js" fn ffi_dot_env(opts : @ffi.Js) -> @ffi.Js = "DotEnv"

///|
extern "js" fn ffi_credentials_config() -> @ffi.Js =
  #| () => import("alchemy/Secrets/Provider").then((m) => m.CredentialsConfig)

///|
extern "js" fn ffi_process_env_opts(disabled : Bool) -> @ffi.Js =
  #| (disabled) => ({ disabled })

///|
extern "js" fn ffi_dot_env_opts(
  has_path : Bool,
  paths : FixedArray[String],
  expand_variables : Bool,
) -> @ffi.Js =
  #| (hasPath, paths, expandVariables) => {
  #|   const o = { expandVariables };
  #|   if (hasPath) o.path = paths.length === 1 ? paths[0] : paths;
  #|   return o;
  #| }

///|
/// Return the `_tag` discriminator identifying this `SecretsEntry`.
///
/// - **Upstream**: `alchemy/Secrets/Provider.Provider._tag`
pub fn SecretsEntry::tag(self : SecretsEntry) -> String {
  @ffi.ffi_to_string(@ffi.ffi_get(@ffi.js(self), "_tag"))
}

///|
/// Extract the Effect `Layer` provided by this `SecretsEntry`.
///
/// - **Upstream**: `alchemy/Secrets/Provider.Provider.layer`
pub fn[E, RIn] SecretsEntry::layer(
  self : SecretsEntry,
) -> @Effect.Layer[@Effect.NoEnv, E, RIn] {
  @Effect.unsafe_layer_from_js(@ffi.ffi_get(@ffi.js(self), "layer"))
}

///|
/// Create a `ProcessEnv` secrets provider entry (`alchemy/Secrets.ProcessEnv`).
///
/// - **Upstream**: `alchemy/Secrets.ProcessEnv`
pub fn process_env(disabled~ : Bool = false) -> SecretsEntry {
  ffi_process_env(ffi_process_env_opts(disabled)).cast()
}

///|
/// Create a `DotEnv` secrets provider entry loading `.env` or ordered explicit file paths.
///
/// - **Upstream**: `alchemy/Secrets.DotEnv`
pub fn dot_env(
  paths~ : ArrayView[String] = [],
  expand_variables~ : Bool = false,
) -> SecretsEntry {
  ffi_dot_env(
    ffi_dot_env_opts(
      paths.length() > 0,
      FixedArray::from_iter(paths.iter()),
      expand_variables,
    ),
  ).cast()
}

///|
/// Combine multiple `SecretsEntry` items into one sequential `Layer` usable in `Stack::define`.
///
/// - **Extension**: MoonBit layer composition helper in `opraying/alchemy/Secrets`.
pub fn stack_secrets_layer(
  entries : ArrayView[SecretsEntry],
) -> @Effect.Layer[@Effect.NoEnv, @Effect.NoError, @Effect.NoEnv] {
  let layers = FixedArray::from_iter(entries.iter().map(fn(e) { @ffi.js(e) }))
  @Effect.unsafe_layer_from_js(@ffi.ffi_array_from_fixed(layers))
}

///|
/// Return the shell-pinned `CredentialsConfig` layer (`alchemy/Secrets/Provider.CredentialsConfig`).
///
/// - **Upstream**: `alchemy/Secrets/Provider.CredentialsConfig`
pub fn credentials_config() -> @Effect.Layer[
  @Effect.NoEnv,
  @Effect.NoError,
  @Effect.NoEnv,
] {
  @Effect.Layer::unsafe_from_promise(ffi_credentials_config)
}
