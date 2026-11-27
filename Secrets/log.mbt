/// - **Overlay**: Secrets log helpers over `alchemy/Secrets/Log`.

///|
/// Emit a debug log summarizing secret keys loaded from `source`.
///
/// - **Upstream**: `alchemy/Secrets/Log.logLoadedKeys`
pub fn[R] log_loaded_keys(
  source : String,
  keys : ArrayView[String],
) -> @Effect.Effect[Unit, @Effect.NoError, R] {
  @Effect.unsafe_from_js(
    ffi_log_loaded_keys(
      source,
      @ffi.ffi_array_from_fixed(FixedArray::from_iter(keys.iter().map(@ffi.js))),
    ),
  )
}
