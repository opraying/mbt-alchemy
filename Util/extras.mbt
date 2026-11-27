/// - **Overlay**: Additional Util helpers for casing, data normalization, equality, base64, IP CIDR, paths, MD5, and redaction.

///|
/// Default placeholder inserted when redacting secret material.
///
/// - **Upstream**: `alchemy/Util/Redaction.DEFAULT_REDACTION_MARKER`
pub let default_redaction_marker : String = "<redacted>"

///|
/// Recursively convert object keys in `value` to camelCase.
///
/// - **Upstream**: `alchemy/Util/camel.toCamelCase`
pub fn to_camel_case_json(value : Json) -> Json {
  @ffi.ffi_js_to_json(ffi_to_camel_case(@ffi.ffi_json_to_js(value)))
}

///|
/// Recursively drop `null` object fields from `value`.
///
/// - **Upstream**: `alchemy/Util/data.stripNullFields`
pub fn strip_null_fields_json(value : Json) -> Json {
  @ffi.ffi_js_to_json(ffi_strip_null_fields(@ffi.ffi_json_to_js(value)))
}

///|
/// Recursively sort object keys in `value` for deterministic comparison/serialization.
///
/// - **Upstream**: `alchemy/Util/stable.stableValue`
pub fn stable_value(value : Json) -> Json {
  @ffi.ffi_js_to_json(ffi_stable_value(@ffi.ffi_json_to_js(value)))
}

///|
/// Compare two string maps for exact key/value equality.
///
/// - **Upstream**: `alchemy/Util/equal.recordsEqual`
pub fn records_equal(a : Map[String, String], b : Map[String, String]) -> Bool {
  ffi_records_equal(
    @ffi.ffi_map_to_record(a, @ffi.js),
    @ffi.ffi_map_to_record(b, @ffi.js),
  )
}

///|
/// Return `true` when `observed` differs from the fields/elements specified in `desired`.
///
/// - **Upstream**: `alchemy/Util/equal.subsetDiffers`
pub fn subset_differs(desired : Json, observed : Json) -> Bool {
  ffi_subset_differs(
    @ffi.ffi_json_to_js(desired),
    @ffi.ffi_json_to_js(observed),
  )
}

///|
/// Compare two string slices regardless of element order.
///
/// - **Upstream**: `alchemy/Util/equal.arrayEqualsUnordered`
pub fn array_equals_unordered(
  a : ArrayView[String],
  b : ArrayView[String],
) -> Bool {
  ffi_array_equals_unordered(
    @ffi.ffi_array_from_fixed(FixedArray::from_iter(a.iter().map(@ffi.js))),
    @ffi.ffi_array_from_fixed(FixedArray::from_iter(b.iter().map(@ffi.js))),
  )
}

///|
/// Encode raw `Bytes` into standard base64 text.
///
/// - **Upstream**: `alchemy/Util/base64.bytesToBase64`
pub fn bytes_to_base64(bytes : Bytes) -> String {
  ffi_bytes_to_base64(@ffi.js(bytes))
}

///|
/// Decode base64 text into raw `Bytes`.
///
/// - **Upstream**: `alchemy/Util/base64.base64ToBytes`
pub fn base64_to_bytes(encoded : String) -> Bytes {
  ffi_base64_to_bytes(encoded).cast()
}

///|
/// Canonicalize an IPv4 or IPv6 CIDR string into normalized network notation.
///
/// - **Upstream**: `alchemy/Util/ip-address.canonicalCidr`
pub fn canonical_cidr(cidr : String) -> String {
  ffi_canonical_cidr(cidr)
}

///|
/// Return `true` if `candidate` resolves inside `directory` relative to `base`.
///
/// - **Upstream**: `alchemy/Util/isPathWithin.isPathWithin`
pub fn is_path_within(
  directory : String,
  candidate : String,
  base : String,
) -> Bool {
  ffi_is_path_within(directory, candidate, base)
}

///|
/// Compute the lowercase hex MD5 digest of `input`.
///
/// - **Upstream**: `alchemy/Util/md5.md5`
pub fn[R] md5(input : String) -> @Effect.Effect[String, @Effect.NoError, R] {
  @Effect.unsafe_from_js(@ffi.ffi_lazy_effect(fn() { ffi_md5_str(input) }))
}

///|
/// Compute the lowercase hex MD5 digest of raw `Bytes`.
///
/// - **Upstream**: `alchemy/Util/md5.md5`
pub fn[R] md5_bytes(
  input : Bytes,
) -> @Effect.Effect[String, @Effect.NoError, R] {
  @Effect.unsafe_from_js(
    @ffi.ffi_lazy_effect(fn() { ffi_md5_bytes(@ffi.js(input)) }),
  )
}

///|
/// Pick a redaction marker distinct from every secret in `secrets`.
///
/// - **Upstream**: `alchemy/Util/Redaction.redactionMarker`
pub fn redaction_marker(
  secrets : ArrayView[String],
  preferred? : String,
) -> String {
  let pref = match preferred {
    Some(p) => @ffi.js(p)
    None => @ffi.ffi_undefined()
  }
  ffi_redaction_marker(
    @ffi.ffi_array_from_fixed(
      FixedArray::from_iter(secrets.iter().map(@ffi.js)),
    ),
    pref,
  )
}

///|
/// Redact raw and derived forms of `secrets` inside plain `text`.
///
/// - **Upstream**: `alchemy/Util/Redaction.redactText`
pub fn redact_text(
  text : String,
  secrets : ArrayView[String],
  marker? : String,
) -> String {
  let mark = match marker {
    Some(m) => @ffi.js(m)
    None => @ffi.ffi_undefined()
  }
  ffi_redact_text(
    text,
    @ffi.ffi_array_from_fixed(
      FixedArray::from_iter(secrets.iter().map(@ffi.js)),
    ),
    mark,
  )
}

///|
/// Redact string leaf values inside a JSON payload string without escaping valid JSON structure.
///
/// - **Upstream**: `alchemy/Util/Redaction.redactJson`
pub fn redact_json(
  text : String,
  secrets : ArrayView[String],
  marker? : String,
) -> String {
  let mark = match marker {
    Some(m) => @ffi.js(m)
    None => @ffi.ffi_undefined()
  }
  ffi_redact_json(
    text,
    @ffi.ffi_array_from_fixed(
      FixedArray::from_iter(secrets.iter().map(@ffi.js)),
    ),
    mark,
  )
}
