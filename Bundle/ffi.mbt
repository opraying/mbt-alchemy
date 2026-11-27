/// - **Overlay**: JS FFI declarations for Bundle output location, byte extraction, and PurePlugin helpers.

///|
#module("alchemy/Bundle/Bundle")
extern "js" fn ffi_has_output_location(opts : @ffi.Js) -> Bool = "hasOutputLocation"

///|
extern "js" fn ffi_output_dir_arg(
  stack : String,
  stage : String,
  fqn : String,
) -> @ffi.Js =
  #| (stack, stage, fqn) => ({ stack, stage, fqn })

///|
#module("alchemy/Bundle/Bundle")
extern "js" fn ffi_output_directory(resource : @ffi.Js) -> @ffi.Js = "outputDirectory"

///|
extern "js" fn ffi_bundle_file_bytes(file : @ffi.Js) -> @ffi.Js =
  #| (file) => typeof file.content === "string" ? new TextEncoder().encode(file.content) : new Uint8Array(file.content)

///|
extern "js" fn ffi_default_pure_packages() -> @ffi.Js =
  #| () => import("alchemy/Bundle/PurePlugin").then((m) => m.DEFAULT_PURE_PACKAGES)

///|
#module("alchemy/Bundle/PurePlugin")
extern "js" fn ffi_package_name_from_id(id : String) -> @ffi.Js = "packageNameFromId"
