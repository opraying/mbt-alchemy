/// - **Overlay**: Dev-server output helpers over `alchemy/Command/Dev`.

///|
/// Extract the first `http://` or `https://` URL from ANSI/console output text.
///
/// - **Upstream**: `alchemy/Command/Dev.extractUrl`
pub fn extract_url(text : String) -> String? {
  @ffi.ffi_to_opt_string(ffi_extract_url(text))
}
