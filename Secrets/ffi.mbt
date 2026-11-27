/// - **Overlay**: JS FFI declarations for Secrets logging helpers.

///|
#module("alchemy/Secrets/Log")
extern "js" fn ffi_log_loaded_keys(source : String, keys : @ffi.Js) -> @ffi.Js = "logLoadedKeys"
