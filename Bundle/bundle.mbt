/// - **Overlay**: Typed Rolldown bundler API (`build`, `BundleConfig`, `BundleOutput`, `BundleError`) over `alchemy/Bundle`.

///|
/// Failure raised while bundling entrypoints with Rolldown.
#derive(Eq, @debug.Debug)
pub(all) suberror BundleError {
  BundleError(message~ : String)
}

///|
pub extend BundleError with Eq::{equal, not_equal}

///|
pub extend BundleError with @debug.Debug::{to_repr}

///|
pub impl Show for BundleError with fn output(self, logger) {
  let BundleError(message~) = self
  logger.write_string(message)
}

///|
pub extend BundleError with Show::{to_string, output}

///|
/// Return the diagnostic message of a `BundleError`.
///
/// - **Upstream**: `alchemy/Bundle.BundleError`
pub fn BundleError::message(self : BundleError) -> String {
  let BundleError(message~) = self
  message
}

///|
/// Opaque runtime handle representing one emitted asset or JS chunk from a bundle.
#external
pub type BundleFile

///|
/// Return the relative output path of this `BundleFile`.
///
/// - **Upstream**: `alchemy/Bundle.BundleFile.path`
pub fn BundleFile::path(self : BundleFile) -> String {
  @ffi.ffi_to_string(@ffi.ffi_get(@ffi.js(self), "path"))
}

///|
/// Return the SHA-256 hex digest of this `BundleFile`.
///
/// - **Upstream**: `alchemy/Bundle.BundleFile.hash`
pub fn BundleFile::hash(self : BundleFile) -> String {
  @ffi.ffi_to_string(@ffi.ffi_get(@ffi.js(self), "hash"))
}

///|
/// Return the optional platform module type tag (e.g. `"Text"` or `"CompiledWasm"`).
///
/// - **Upstream**: `alchemy/Bundle.BundleFile.type`
pub fn BundleFile::module_type(self : BundleFile) -> String? {
  let v = @ffi.ffi_get(@ffi.js(self), "type")
  if @ffi.ffi_is_nullish(v) {
    None
  } else {
    Some(@ffi.ffi_to_string(v))
  }
}

///|
/// Return UTF-8 text content if `content` is a JS string (or stringify fallback).
///
/// - **Upstream**: `alchemy/Bundle.BundleFile.content`
pub fn BundleFile::content_text(self : BundleFile) -> String {
  @ffi.ffi_to_string(@ffi.ffi_get(@ffi.js(self), "content"))
}

///|
/// Complete Rolldown bundle result containing emitted files and an aggregate content digest.
#external
pub type BundleOutput

///|
/// Return the aggregate SHA-256 hash of every file in the bundle.
///
/// - **Upstream**: `alchemy/Bundle.BundleOutput.hash`
pub fn BundleOutput::hash(self : BundleOutput) -> String {
  @ffi.ffi_to_string(@ffi.ffi_get(@ffi.js(self), "hash"))
}

///|
/// Return all emitted `BundleFile`s (first entry is the entrypoint).
///
/// - **Upstream**: `alchemy/Bundle.BundleOutput.files`
pub fn BundleOutput::files(self : BundleOutput) -> Array[BundleFile] {
  let fixed = @ffi.ffi_to_fixed_array(@ffi.ffi_get(@ffi.js(self), "files"))
  Array::from_fixed_array(fixed).map(fn(x) { x.cast() })
}

///|
#module("alchemy/Bundle/Bundle")
extern "js" fn ffi_bundle_build(
  input_opts : @ffi.Js,
  output_opts : @ffi.Js,
  extra_opts : @ffi.Js,
) -> @ffi.Js = "build"

///|
/// Standard Rolldown `resolve.conditionNames` for Bun bundles.
///
/// - **Upstream**: `alchemy/Bundle.BUN_CONDITION_NAMES`
pub fn bun_condition_names() -> Array[String] {
  ["bun", "module", "default"]
}

///|
/// Standard Rolldown `resolve.conditionNames` for Node bundles.
///
/// - **Upstream**: `alchemy/Bundle.NODE_CONDITION_NAMES`
pub fn node_condition_names() -> Array[String] {
  ["node", "module", "default"]
}

///|
/// Build a Rolldown bundle using JSON-compatible `input_options`, optional
/// `output_options`, optional `extra_options`, and optional `pure` toggle
/// (controls Alchemy's `annotate-pure` plugin; pass `pure=false` for MoonBit
/// browser bundles to preserve module side effects and speed up builds).
///
/// - **Upstream**: `alchemy/Bundle.build`
pub fn[R] build(
  input_options : Json,
  output_options? : Json,
  extra_options? : Json,
  pure? : Bool,
) -> @Effect.Effect[BundleOutput, BundleError, R] {
  let out_js = match output_options {
    Some(o) => @ffi.ffi_json_to_js(o)
    None => @ffi.ffi_undefined()
  }
  let merged_extra : Json? = match (extra_options, pure) {
    (Some(Object(m)), Some(p)) => {
      let copy : Map[String, Json] = Map([])
      for k, v in m {
        copy.set(k, v)
      }
      copy.set("pure", Json::boolean(p))
      Some(Json::object(copy))
    }
    (None, Some(p)) => Some(Json::object({ "pure": Json::boolean(p) }))
    (other, _) => other
  }
  let extra_js = match merged_extra {
    Some(e) => @ffi.ffi_json_to_js(e)
    None => @ffi.ffi_undefined()
  }
  let raw : @Effect.Effect[BundleOutput, BundleError, R] = @Effect.unsafe_from_js(
    ffi_bundle_build(@ffi.ffi_json_to_js(input_options), out_js, extra_js),
  )
  raw.decode_error_raw(fn(r) { BundleError(message=r.message()) })
}
