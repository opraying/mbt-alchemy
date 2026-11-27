/// - **Overlay**: JS FFI declarations for Auth paths, hints, env readers, profile validation, and stores.

///|
#module("alchemy/Auth/Paths")
extern "js" fn ffi_config_file_path() -> String = "configFilePath"

///|
#module("alchemy/Auth/Paths")
extern "js" fn ffi_profile_state_stores_dir_path(profile : String) -> String = "profileStateStoresDirPath"

///|
#module("alchemy/Auth/Credentials")
extern "js" fn ffi_credentials_file_path(
  profile : String,
  provider : String,
) -> String = "credentialsFilePath"

///|
#module("alchemy/Auth/AuthProvider")
extern "js" fn ffi_refresh_hint(provider : String, profile : String) -> String = "refreshHint"

///|
#module("alchemy/Auth/AuthProvider")
extern "js" fn ffi_reconfigure_hint(
  provider : String,
  profile : String,
) -> String = "reconfigureHint"

///|
#module("alchemy/Auth/Profile")
extern "js" fn ffi_validate_profile_name(name : String) -> @ffi.Js = "validateProfileName"

///|
#module("alchemy/Auth/Env")
extern "js" fn ffi_get_env(key : String) -> @ffi.Js = "getEnv"

///|
#module("alchemy/Auth/Env")
extern "js" fn ffi_get_env_required(key : String) -> @ffi.Js = "getEnvRequired"

///|
extern "js" fn ffi_auth_method3(
  obj : @ffi.Js,
  name : String,
  a : @ffi.Js,
  b : @ffi.Js,
  c : @ffi.Js,
) -> @ffi.Js =
  #| (obj, name, a, b, c) => obj[name](a, b, c)
