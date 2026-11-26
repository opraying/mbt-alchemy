///|
/// - **Overlay**: RFC4648 base32 encoding and lazy Node-safe physical name generator.
let base32_alphabet : String = "abcdefghijklmnopqrstuvwxyz234567"

///|
/// Encode arbitrary bytes using RFC 4648 lowercase base32 without padding (DNS/S3 compatible).
///
/// - **Upstream**: `alchemy/Util/base32.base32`
pub fn base32(bytes : Bytes) -> String {
  let n = bytes.length()
  if n == 0 {
    return ""
  }
  let buf = StringBuilder()
  let mut acc = 0
  let mut bits = 0
  for i = 0; i < n; i = i + 1 {
    acc = (acc << 8) | bytes[i].to_int()
    bits = bits + 8
    while bits >= 5 {
      let idx = (acc >> (bits - 5)) & 31
      buf.write_char(base32_alphabet[idx].unsafe_to_char())
      bits = bits - 5
    }
  }
  if bits > 0 {
    let idx = (acc << (5 - bits)) & 31
    buf.write_char(base32_alphabet[idx].unsafe_to_char())
  }
  buf.to_string()
}

///|
extern "js" fn ffi_create_physical_name(
  id : String,
  prefix : String?,
  instance_id : String?,
  suffix_length : Int32,
  max_length : Int32,
  delimiter : String,
  lowercase : Bool,
  forbidden_prefixes : FixedArray[String],
) -> () -> @ffi.Js =
  #| (id, prefix, instanceId, suffixLength, maxLength, delimiter, lowercase, forbiddenPrefixes) => () =>
  #|   import("alchemy/PhysicalName").then((m) =>
  #|     m.createPhysicalName({
  #|       id,
  #|       prefix,
  #|       instanceId,
  #|       suffixLength,
  #|       maxLength,
  #|       delimiter,
  #|       lowercase,
  #|       forbiddenPrefixes,
  #|     })
  #|   )

///|
/// Generate a DNS/cloud-safe deterministic physical name within `Stack`, `Stage`, and `ResourceContext`.
/// Loads `alchemy/PhysicalName` lazily so neutral/Hermes bundles without `node:crypto` prune it safely.
///
/// - **Upstream**: `alchemy/PhysicalName.createPhysicalName`
pub fn[R] create_physical_name(
  id : String,
  prefix? : String,
  instance_id? : String,
  suffix_length~ : Int32 = 16,
  max_length~ : Int32 = 64,
  delimiter~ : String = "-",
  lowercase~ : Bool = false,
  forbidden_prefixes~ : ArrayView[String] = [],
) -> @Effect.Effect[String, @Effect.NoError, R] {
  let fp = FixedArray::from_iter(forbidden_prefixes.iter())
  let load_effect = ffi_create_physical_name(
    id, prefix, instance_id, suffix_length, max_length, delimiter, lowercase, fp,
  )
  let inner : @Effect.Effect[
    @Effect.Effect[String, @Effect.NoError, R],
    @Effect.NoError,
    R,
  ] = @Effect.unsafe_from_js(@ffi.ffi_promise(load_effect))
  @Effect.gen(g => {
    let e = inner.bind(g)
    e.bind(g)
  })
}
