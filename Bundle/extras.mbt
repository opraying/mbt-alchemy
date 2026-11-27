/// - **Overlay**: Additional Bundle location, binary content, and PurePlugin helpers over `alchemy/Bundle/*`.

///|
/// Return `true` when `output_options` specifies an explicit `dir` or `file`.
///
/// - **Upstream**: `alchemy/Bundle/Bundle.hasOutputLocation`
pub fn has_output_location(output_options : Json) -> Bool {
  ffi_has_output_location(@ffi.ffi_json_to_js(output_options))
}

///|
/// Compute the `.alchemy/bundles/<stack>-<stage>-<fqn>` directory for a bundled resource.
///
/// - **Upstream**: `alchemy/Bundle/Bundle.outputDirectory`
pub fn[R : @Path.HasPath] output_directory(
  stack : String,
  stage : String,
  fqn : String,
) -> @Effect.Effect[String, @Effect.NoError, R] {
  let _ : (R) -> @Effect.Provided[@Path.Path] = @Path.HasPath::path_cap
  @Effect.unsafe_from_js(
    ffi_output_directory(ffi_output_dir_arg(stack, stage, fqn)),
  )
}

///|
/// Extract `BundleFile` content as raw `Bytes` (encoding string text as UTF-8 when needed).
///
/// - **Upstream**: `alchemy/Bundle/Bundle.BundleFile.content`
pub fn BundleFile::content_bytes(self : BundleFile) -> Bytes {
  ffi_bundle_file_bytes(@ffi.js(self)).cast()
}

///|
/// Return the default package patterns treated as pure by `purePlugin`.
///
/// - **Upstream**: `alchemy/Bundle/PurePlugin.DEFAULT_PURE_PACKAGES`
pub fn[R] default_pure_packages() -> @Effect.Effect[
  Array[String],
  @Effect.NoError,
  R,
] {
  let raw : @Effect.Effect[@ffi.Js, @Effect.NoError, R] = @Effect.unsafe_from_js(
    @ffi.ffi_promise(ffi_default_pure_packages),
  )
  raw.map(fn(arr) {
    Array::from_fixed_array(@ffi.ffi_to_fixed_array(arr)).map(fn(x) {
      (x.cast() : String)
    })
  })
}

///|
/// Extract the npm package name (scoped or unscoped) from a resolved module path under `node_modules/`.
///
/// - **Upstream**: `alchemy/Bundle/PurePlugin.packageNameFromId`
pub fn package_name_from_id(id : String) -> String? {
  @ffi.ffi_to_opt_string(ffi_package_name_from_id(id))
}
