/// - **Overlay**: Additional Auth path, hint, env, profile validation, and store helpers over `alchemy/Auth/*`.

///|
/// Return the path to Alchemy's profile manifest configuration file.
///
/// - **Upstream**: `alchemy/Auth/Paths.configFilePath`
pub fn config_file_path() -> String {
  ffi_config_file_path()
}

///|
/// Return the per-profile state-stores directory path.
///
/// - **Upstream**: `alchemy/Auth/Paths.profileStateStoresDirPath`
pub fn profile_state_stores_dir_path(profile : String) -> String {
  ffi_profile_state_stores_dir_path(profile)
}

///|
/// Return the credential file path for `(profile, provider)`.
///
/// - **Upstream**: `alchemy/Auth/Credentials.credentialsFilePath`
pub fn credentials_file_path(profile : String, provider : String) -> String {
  ffi_credentials_file_path(profile, provider)
}

///|
/// Format the standard CLI remediation hint for refreshing expired provider credentials.
///
/// - **Upstream**: `alchemy/Auth/AuthProvider.refreshHint`
pub fn refresh_hint(provider : String, profile : String) -> String {
  ffi_refresh_hint(provider, profile)
}

///|
/// Format the standard CLI remediation hint for reconfiguring a provider on a profile.
///
/// - **Upstream**: `alchemy/Auth/AuthProvider.reconfigureHint`
pub fn reconfigure_hint(provider : String, profile : String) -> String {
  ffi_reconfigure_hint(provider, profile)
}

///|
/// Validate an Alchemy profile name against upstream naming rules.
///
/// - **Upstream**: `alchemy/Auth/Profile.validateProfileName`
pub fn[R] validate_profile_name(
  name : String,
) -> @Effect.Effect[String, AuthError, R] {
  let raw : @Effect.Effect[String, @Effect.RawError, R] = @Effect.unsafe_from_js(
    ffi_validate_profile_name(name),
  )
  raw.map_error(AuthError::from_raw)
}

///|
/// Read an optional environment/config variable via Alchemy's ambient ConfigProvider.
///
/// - **Upstream**: `alchemy/Auth/Env.getEnv`
pub fn[R] get_env(key : String) -> @Effect.Effect[String?, AuthError, R] {
  let raw : @Effect.Effect[@ffi.Js, @Effect.RawError, R] = @Effect.unsafe_from_js(
    ffi_get_env(key),
  )
  raw.map_error(AuthError::from_raw).map(@ffi.ffi_to_opt_string)
}

///|
/// Read a required environment/config variable, failing with `AuthError` if unset.
///
/// - **Upstream**: `alchemy/Auth/Env.getEnvRequired`
pub fn[R] get_env_required(
  key : String,
) -> @Effect.Effect[String, AuthError, R] {
  let raw : @Effect.Effect[String, @Effect.RawError, R] = @Effect.unsafe_from_js(
    ffi_get_env_required(key),
  )
  raw.map_error(AuthError::from_raw)
}

///|
/// Read the synthesized profile manifest as JSON.
///
/// - **Upstream**: `alchemy/Auth/Profile.ProfileStoreService.readManifest`
pub fn[R] ProfileStore::read_manifest_json(
  self : ProfileStore,
) -> @Effect.Effect[Json, AuthError, R] {
  let raw : @Effect.Effect[@ffi.Js, @Effect.RawError, R] = @Effect.unsafe_from_js(
    @ffi.ffi_get(@ffi.js(self), "readManifest"),
  )
  raw.map_error(AuthError::from_raw).map(@ffi.ffi_js_to_json)
}

///|
/// Fetch a profile entry by `name` as JSON, returning `None` if absent.
///
/// - **Upstream**: `alchemy/Auth/Profile.ProfileStoreService.getProfile`
pub fn[R] ProfileStore::get_profile_json(
  self : ProfileStore,
  name : String,
) -> @Effect.Effect[Json?, AuthError, R] {
  let raw : @Effect.Effect[@ffi.Js, @Effect.RawError, R] = @Effect.unsafe_from_js(
    @ffi.ffi_method1(@ffi.js(self), "getProfile", @ffi.js(name)),
  )
  raw
  .map_error(AuthError::from_raw)
  .map(fn(v) {
    if @ffi.ffi_is_nullish(v) {
      None
    } else {
      Some(@ffi.ffi_js_to_json(v))
    }
  })
}

///|
/// Fetch a profile entry by `name` as JSON, failing with `AuthError` if it does not exist.
///
/// - **Upstream**: `alchemy/Auth/Profile.ProfileStoreService.ensureProfile`
pub fn[R] ProfileStore::ensure_profile_json(
  self : ProfileStore,
  name : String,
) -> @Effect.Effect[Json, AuthError, R] {
  let raw : @Effect.Effect[@ffi.Js, @Effect.RawError, R] = @Effect.unsafe_from_js(
    @ffi.ffi_method1(@ffi.js(self), "ensureProfile", @ffi.js(name)),
  )
  raw.map_error(AuthError::from_raw).map(@ffi.ffi_js_to_json)
}

///|
/// Create a new named profile on disk.
///
/// - **Upstream**: `alchemy/Auth/Profile.ProfileStoreService.createProfile`
pub fn[R] ProfileStore::create_profile(
  self : ProfileStore,
  name : String,
) -> @Effect.Effect[Unit, AuthError, R] {
  let raw : @Effect.Effect[Unit, @Effect.RawError, R] = @Effect.unsafe_from_js(
    @ffi.ffi_method1(@ffi.js(self), "createProfile", @ffi.js(name)),
  )
  raw.map_error(AuthError::from_raw)
}

///|
/// Rename an existing profile from `name` to `new_name`.
///
/// - **Upstream**: `alchemy/Auth/Profile.ProfileStoreService.renameProfile`
pub fn[R] ProfileStore::rename_profile(
  self : ProfileStore,
  name : String,
  new_name : String,
) -> @Effect.Effect[Unit, AuthError, R] {
  let raw : @Effect.Effect[Unit, @Effect.RawError, R] = @Effect.unsafe_from_js(
    @ffi.ffi_method2(
      @ffi.js(self),
      "renameProfile",
      @ffi.js(name),
      @ffi.js(new_name),
    ),
  )
  raw.map_error(AuthError::from_raw)
}

///|
/// Resolve the currently active profile selection (`{ name, source }`) as JSON.
///
/// - **Upstream**: `alchemy/Auth/Profile.ProfileStoreService.current`
pub fn[R] ProfileStore::current_json(
  self : ProfileStore,
) -> @Effect.Effect[Json, AuthError, R] {
  let raw : @Effect.Effect[@ffi.Js, @Effect.RawError, R] = @Effect.unsafe_from_js(
    @ffi.ffi_get(@ffi.js(self), "current"),
  )
  raw.map_error(AuthError::from_raw).map(@ffi.ffi_js_to_json)
}

///|
/// Write provider configuration JSON for `(profile, provider)`.
///
/// - **Upstream**: `alchemy/Auth/Profile.ProfileStoreService.setProviderConfig`
pub fn[R] ProfileStore::set_provider_config_json(
  self : ProfileStore,
  profile : String,
  provider : String,
  values : Json,
) -> @Effect.Effect[Unit, AuthError, R] {
  let raw : @Effect.Effect[Unit, @Effect.RawError, R] = @Effect.unsafe_from_js(
    ffi_auth_method3(
      @ffi.js(self),
      "setProviderConfig",
      @ffi.js(profile),
      @ffi.js(provider),
      @ffi.ffi_json_to_js(values),
    ),
  )
  raw.map_error(AuthError::from_raw)
}

///|
/// Delete stored configuration for `(profile, provider)`, returning whether it existed.
///
/// - **Upstream**: `alchemy/Auth/Profile.ProfileStoreService.deleteProviderConfig`
pub fn[R] ProfileStore::delete_provider_config(
  self : ProfileStore,
  profile : String,
  provider : String,
) -> @Effect.Effect[Bool, AuthError, R] {
  let raw : @Effect.Effect[Bool, @Effect.RawError, R] = @Effect.unsafe_from_js(
    @ffi.ffi_method2(
      @ffi.js(self),
      "deleteProviderConfig",
      @ffi.js(profile),
      @ffi.js(provider),
    ),
  )
  raw.map_error(AuthError::from_raw)
}

///|
/// Delete a profile by `name`, returning whether it existed.
///
/// - **Upstream**: `alchemy/Auth/Profile.ProfileStoreService.deleteProfile`
pub fn[R] ProfileStore::delete_profile(
  self : ProfileStore,
  name : String,
) -> @Effect.Effect[Bool, AuthError, R] {
  let raw : @Effect.Effect[Bool, @Effect.RawError, R] = @Effect.unsafe_from_js(
    @ffi.ffi_method1(@ffi.js(self), "deleteProfile", @ffi.js(name)),
  )
  raw.map_error(AuthError::from_raw)
}

///|
/// Delete stored credentials for `(profile, provider)`.
///
/// - **Upstream**: `alchemy/Auth/Credentials.CredentialsStoreService.delete`
pub fn[R] CredentialsStore::delete(
  self : CredentialsStore,
  profile : String,
  provider : String,
) -> @Effect.Effect[Unit, AuthError, R] {
  let raw : @Effect.Effect[Unit, @Effect.RawError, R] = @Effect.unsafe_from_js(
    @ffi.ffi_method2(
      @ffi.js(self),
      "delete",
      @ffi.js(profile),
      @ffi.js(provider),
    ),
  )
  raw.map_error(AuthError::from_raw)
}

///|
/// Delete all credentials stored under `profile`.
///
/// - **Upstream**: `alchemy/Auth/Credentials.CredentialsStoreService.deleteProfile`
pub fn[R] CredentialsStore::delete_profile(
  self : CredentialsStore,
  profile : String,
) -> @Effect.Effect[Unit, AuthError, R] {
  let raw : @Effect.Effect[Unit, @Effect.RawError, R] = @Effect.unsafe_from_js(
    @ffi.ffi_method1(@ffi.js(self), "deleteProfile", @ffi.js(profile)),
  )
  raw.map_error(AuthError::from_raw)
}
