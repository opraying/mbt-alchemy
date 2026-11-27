/// - **Overlay**: JS FFI declarations for Alchemy core helpers and built-in resources.

///|
#module("alchemy/FQN")
extern "js" fn ffi_encode_fqn(fqn : String) -> String = "encodeFqn"

///|
#module("alchemy/FQN")
extern "js" fn ffi_decode_fqn(filename : String) -> String = "decodeFqn"

///|
#module("alchemy/FQN")
extern "js" fn ffi_parse_fqn(fqn : String) -> @ffi.Js = "parseFqn"

///|
#module("alchemy/FQN")
extern "js" fn ffi_fqn_to_path(ns : @ffi.Js) -> @ffi.Js = "toPath"

///|
#module("alchemy/FQN")
extern "js" fn ffi_fqn_from_path(path : @ffi.Js) -> @ffi.Js = "fromPath"

///|
#module("alchemy/Output")
extern "js" fn ffi_has_outputs(value : @ffi.Js) -> Bool = "hasOutputs"

///|
#module("alchemy/Output")
extern "js" fn ffi_is_output(value : @ffi.Js) -> Bool = "isOutput"

///|
#module("alchemy/Output")
extern "js" fn ffi_output_evaluate_available(
  expr : @ffi.Js,
  upstream : @ffi.Js,
) -> @ffi.Js = "evaluateAvailable"

///|
extern "js" fn ffi_deep_equal_opts(strip_nullish : Bool) -> @ffi.Js =
  #| (stripNullish) => ({ stripNullish })

///|
#module("alchemy/Diff")
extern "js" fn ffi_deep_equal_with(
  a : @ffi.Js,
  b : @ffi.Js,
  opts : @ffi.Js,
) -> Bool = "deepEqual"

///|
#module("alchemy/Diff")
extern "js" fn ffi_dedupe_bindings(bindings : @ffi.Js) -> @ffi.Js = "dedupeBindings"

///|
#module("alchemy/Diff")
extern "js" fn ffi_diff_bindings(olds : @ffi.Js, news : @ffi.Js) -> @ffi.Js = "diffBindings"

///|
extern "js" fn ffi_stamped_mode_arg(mode : @ffi.Js, attr : @ffi.Js) -> @ffi.Js =
  #| (providerMode, attr) => ({ providerMode, attr })

///|
#module("alchemy/ProviderMode")
extern "js" fn ffi_stamped_mode(row : @ffi.Js) -> String = "stampedMode"

///|
#module("alchemy/Tags")
extern "js" fn ffi_strip_internal_tags(tags : @ffi.Js) -> @ffi.Js = "stripInternalTags"

///|
#module("alchemy/Tags")
extern "js" fn ffi_has_tags(expected : @ffi.Js, tags : @ffi.Js) -> Bool = "hasTags"

///|
#module("alchemy/Tags")
extern "js" fn ffi_create_tags_list(tags : @ffi.Js) -> @ffi.Js = "createTagsList"

///|
#module("alchemy/Tags")
extern "js" fn ffi_diff_tags(olds : @ffi.Js, news : @ffi.Js) -> @ffi.Js = "diffTags"

///|
#module("alchemy/Tags")
extern "js" fn ffi_create_internal_tags(id : String) -> @ffi.Js = "createInternalTags"

///|
#module("alchemy/Tags")
extern "js" fn ffi_has_alchemy_tags(id : String, tags : @ffi.Js) -> @ffi.Js = "hasAlchemyTags"

///|
#module("alchemy/InstanceId")
extern "js" fn ffi_generate_instance_id() -> @ffi.Js = "generateInstanceId"

///|
extern "js" fn ffi_load_random_resource() -> @ffi.Js =
  #| () => import("alchemy/Random").then((m) => m.Random)

///|
extern "js" fn ffi_load_random_provider() -> @ffi.Js =
  #| () => import("alchemy/Random").then((m) => m.RandomProvider())

///|
extern "js" fn ffi_load_key_pair_resource() -> @ffi.Js =
  #| () => import("alchemy/KeyPair").then((m) => m.KeyPair)

///|
extern "js" fn ffi_load_key_pair_provider() -> @ffi.Js =
  #| () => import("alchemy/KeyPair").then((m) => m.KeyPairProvider())
