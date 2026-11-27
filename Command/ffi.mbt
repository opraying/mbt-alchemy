/// - **Overlay**: JS FFI declarations for Command.Dev helpers.

///|
#module("alchemy/Command/Dev")
extern "js" fn ffi_extract_url(text : String) -> @ffi.Js = "extractUrl"
