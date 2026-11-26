/// - **Overlay**: Authentication providers, profile store, credential store, and path helpers over `alchemy/Auth`.

///|
/// Errors raised during credential resolution, profile loading, or OAuth refresh.
#derive(Eq, @debug.Debug)
pub(all) suberror AuthError {
  AuthError(message~ : String)
  NeedsReauth(provider~ : String, profile~ : String, message~ : String)
}

///|
pub extend AuthError with Eq::{equal, not_equal}

///|
pub extend AuthError with @debug.Debug::{to_repr}

///|
pub impl Show for AuthError with fn output(self, logger) {
  logger.write_string(self.message())
}

///|
pub extend AuthError with Show::{to_string, output}

///|
/// Return the diagnostic error message of an `AuthError`.
///
/// - **Upstream**: `alchemy/Auth.AuthError`
pub fn AuthError::message(self : AuthError) -> String {
  match self {
    AuthError(message~) => message
    NeedsReauth(message~, ..) => message
  }
}

///|
fn raw_auth_str(raw : @Effect.RawError, key : String) -> String {
  match raw.get(key) {
    Some(String(s)) => s
    Some(other) => other.stringify()
    None => ""
  }
}

///|
/// Decode a raw JavaScript error into `AuthError`.
///
/// - **Extension**: MoonBit raw error decoder in `opraying/alchemy/Auth`.
pub fn AuthError::from_raw(raw : @Effect.RawError) -> AuthError {
  let msg = raw.message()
  match raw.tag() {
    "NeedsReauth" => {
      let provider = raw_auth_str(raw, "provider")
      let profile = raw_auth_str(raw, "profile")
      NeedsReauth(provider~, profile~, message=msg)
    }
    _ => AuthError(message=msg)
  }
}

///|
/// Registered authentication providers map keyed by provider name (`"AuthProviders"`).
#external
pub type AuthProviders

///|
pub impl @Effect.ServiceTag for AuthProviders with fn service_id() {
  "AuthProviders"
}

///|
pub extend AuthProviders with @Effect.ServiceTag::{service_id}

///|
/// Capability proof that `AuthProviders` is present in `R`.
pub(open) trait HasAuthProviders {
  fn auth_providers_cap(Self) -> @Effect.Provided[AuthProviders]
}

///|
pub impl HasAuthProviders for @Effect.Provided[AuthProviders] with fn auth_providers_cap(
  self,
) {
  self
}

///|
/// List registered authentication provider names in `AuthProviders`.
///
/// - **Upstream**: `alchemy/Auth.AuthProviders`
pub fn AuthProviders::provider_names(self : AuthProviders) -> Array[String] {
  Array::from_fixed_array(@ffi.ffi_record_keys(@ffi.js(self)))
}

///|
/// Profile management service (`"Alchemy::ProfileStore"`).
#external
pub type ProfileStore

///|
pub impl @Effect.ServiceTag for ProfileStore with fn service_id() {
  "Alchemy::ProfileStore"
}

///|
pub extend ProfileStore with @Effect.ServiceTag::{service_id}

///|
/// Capability proof that `ProfileStore` is present in `R`.
pub(open) trait HasProfileStore {
  fn profile_store_cap(Self) -> @Effect.Provided[ProfileStore]
}

///|
pub impl HasProfileStore for @Effect.Provided[ProfileStore] with fn profile_store_cap(
  self,
) {
  self
}

///|
/// Per-profile credential store service (`"Alchemy::CredentialsStore"`).
#external
pub type CredentialsStore

///|
pub impl @Effect.ServiceTag for CredentialsStore with fn service_id() {
  "Alchemy::CredentialsStore"
}

///|
pub extend CredentialsStore with @Effect.ServiceTag::{service_id}

///|
/// Capability proof that `CredentialsStore` is present in `R`.
pub(open) trait HasCredentialsStore {
  fn credentials_store_cap(Self) -> @Effect.Provided[CredentialsStore]
}

///|
pub impl HasCredentialsStore for @Effect.Provided[CredentialsStore] with fn credentials_store_cap(
  self,
) {
  self
}

///|
extern "js" fn ffi_auth_providers_live() -> @ffi.Js =
  #| () => import("alchemy/Auth/Registry").then((m) => m.AuthProvidersLive)

///|
extern "js" fn ffi_profile_store_live() -> @ffi.Js =
  #| () => import("alchemy/Auth/Profile").then((m) => m.ProfileStoreLive)

///|
extern "js" fn ffi_credentials_store_live() -> @ffi.Js =
  #| () => import("alchemy/Auth/Credentials").then((m) => m.CredentialsStoreLive)

///|
#module("alchemy/Auth/Paths")
extern "js" fn ffi_auth_root_dir() -> String = "rootDir"

///|
#module("alchemy/Auth/Paths")
extern "js" fn ffi_profiles_dir_path() -> String = "profilesDirPath"

///|
#module("alchemy/Auth/Paths")
extern "js" fn ffi_profile_dir_path(profile : String) -> String = "profileDirPath"

///|
#module("alchemy/Auth/Paths")
extern "js" fn ffi_profile_provider_file_path(
  profile : String,
  provider : String,
) -> String = "profileProviderFilePath"

///|
#module("alchemy/Auth/Paths")
extern "js" fn ffi_credentials_dir_path() -> String = "credentialsDirPath"

///|
#module("alchemy/Auth/Paths")
extern "js" fn ffi_profile_credentials_dir_path(profile : String) -> String = "profileCredentialsDirPath"

///|
/// Live `AuthProviders` Effect `Layer` (`alchemy/Auth.AuthProvidersLive`).
///
/// - **Upstream**: `alchemy/Auth.AuthProvidersLive`
pub fn auth_providers_live() -> @Effect.Layer[
  @Effect.Provided[AuthProviders],
  AuthError,
  @Effect.NoEnv,
] {
  @Effect.Layer::unsafe_from_promise(ffi_auth_providers_live)
}

///|
/// Live `ProfileStore` Effect `Layer` (`alchemy/Auth/Profile.ProfileStoreLive`).
///
/// - **Upstream**: `alchemy/Auth.ProfileStoreLive`
pub fn profile_store_live() -> @Effect.Layer[
  @Effect.Provided[ProfileStore],
  AuthError,
  @Effect.NoEnv,
] {
  @Effect.Layer::unsafe_from_promise(ffi_profile_store_live)
}

///|
/// Live `CredentialsStore` Effect `Layer` (`alchemy/Auth/Credentials.CredentialsStoreLive`).
///
/// - **Upstream**: `alchemy/Auth.CredentialsStoreLive`
pub fn credentials_store_live() -> @Effect.Layer[
  @Effect.Provided[CredentialsStore],
  AuthError,
  @Effect.NoEnv,
] {
  @Effect.Layer::unsafe_from_promise(ffi_credentials_store_live)
}

///|
/// Read `AuthProviders` from context.
///
/// - **Upstream**: `alchemy/Auth.AuthProviders`
pub fn[E, R : HasAuthProviders] auth_providers() -> @Effect.Effect[
  AuthProviders,
  E,
  R,
] {
  @Effect.service(HasAuthProviders::auth_providers_cap)
}

///|
/// Read `ProfileStore` from context.
///
/// - **Upstream**: `alchemy/Auth.ProfileStore`
pub fn[E, R : HasProfileStore] profile_store() -> @Effect.Effect[
  ProfileStore,
  E,
  R,
] {
  @Effect.service(HasProfileStore::profile_store_cap)
}

///|
/// Read `CredentialsStore` from context.
///
/// - **Upstream**: `alchemy/Auth.CredentialsStore`
pub fn[E, R : HasCredentialsStore] credentials_store() -> @Effect.Effect[
  CredentialsStore,
  E,
  R,
] {
  @Effect.service(HasCredentialsStore::credentials_store_cap)
}

///|
/// Return the root Alchemy home directory (`ALCHEMY_HOME` or `~/.alchemy`).
///
/// - **Upstream**: `alchemy/Auth/Paths.rootDir`
pub fn root_dir() -> String {
  ffi_auth_root_dir()
}

///|
/// Return the profiles root directory path.
///
/// - **Upstream**: `alchemy/Auth/Paths.profilesDirPath`
pub fn profiles_dir_path() -> String {
  ffi_profiles_dir_path()
}

///|
/// Return the directory path for a named profile.
///
/// - **Upstream**: `alchemy/Auth/Paths.profileDirPath`
pub fn profile_dir_path(profile : String) -> String {
  ffi_profile_dir_path(profile)
}

///|
/// Return the JSON configuration file path for `(profile, provider)`.
///
/// - **Upstream**: `alchemy/Auth/Paths.profileProviderFilePath`
pub fn profile_provider_file_path(
  profile : String,
  provider : String,
) -> String {
  ffi_profile_provider_file_path(profile, provider)
}

///|
/// Return the root credentials directory path.
///
/// - **Upstream**: `alchemy/Auth/Paths.credentialsDirPath`
pub fn credentials_dir_path() -> String {
  ffi_credentials_dir_path()
}

///|
/// Return the credentials directory path for `profile`.
///
/// - **Upstream**: `alchemy/Auth/Paths.profileCredentialsDirPath`
pub fn profile_credentials_dir_path(profile : String) -> String {
  ffi_profile_credentials_dir_path(profile)
}
