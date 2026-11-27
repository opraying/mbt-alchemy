/// - **Overlay**: JS FFI declarations for Alchemy Util camelCase, normalization, equality, base64, CIDR, path, md5, and redaction helpers.

///|
#module("alchemy/Util/camel")
extern "js" fn ffi_to_camel_case(v : @ffi.Js) -> @ffi.Js = "toCamelCase"

///|
#module("alchemy/Util/data")
extern "js" fn ffi_strip_null_fields(v : @ffi.Js) -> @ffi.Js = "stripNullFields"

///|
#module("alchemy/Util/stable")
extern "js" fn ffi_stable_value(v : @ffi.Js) -> @ffi.Js = "stableValue"

///|
#module("alchemy/Util/equal")
extern "js" fn ffi_records_equal(a : @ffi.Js, b : @ffi.Js) -> Bool = "recordsEqual"

///|
#module("alchemy/Util/equal")
extern "js" fn ffi_subset_differs(
  desired : @ffi.Js,
  observed : @ffi.Js,
) -> Bool = "subsetDiffers"

///|
#module("alchemy/Util/equal")
extern "js" fn ffi_array_equals_unordered(a : @ffi.Js, b : @ffi.Js) -> Bool = "arrayEqualsUnordered"

///|
#module("alchemy/Util/base64")
extern "js" fn ffi_bytes_to_base64(bytes : @ffi.Js) -> String = "bytesToBase64"

///|
#module("alchemy/Util/base64")
extern "js" fn ffi_base64_to_bytes(encoded : String) -> @ffi.Js = "base64ToBytes"

///|
#module("alchemy/Util/ip-address")
extern "js" fn ffi_canonical_cidr(cidr : String) -> String = "canonicalCidr"

///|
#module("alchemy/Util/isPathWithin")
extern "js" fn ffi_is_path_within(
  directory : String,
  candidate : String,
  base : String,
) -> Bool = "isPathWithin"

///|
extern "js" fn ffi_md5_str(input : String) -> @ffi.Js =
  #| (input) => import("alchemy/Util/md5").then((m) => m.md5(input))

///|
extern "js" fn ffi_md5_bytes(input : @ffi.Js) -> @ffi.Js =
  #| (input) => import("alchemy/Util/md5").then((m) => m.md5(input))

///|
#module("alchemy/Util/Redaction")
extern "js" fn ffi_redaction_marker(
  secrets : @ffi.Js,
  preferred : @ffi.Js,
) -> String = "redactionMarker"

///|
#module("alchemy/Util/Redaction")
extern "js" fn ffi_redact_text(
  text : String,
  secrets : @ffi.Js,
  marker : @ffi.Js,
) -> String = "redactText"

///|
#module("alchemy/Util/Redaction")
extern "js" fn ffi_redact_json(
  text : String,
  secrets : @ffi.Js,
  marker : @ffi.Js,
) -> String = "redactJson"
