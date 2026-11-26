// Shared FFI tests for opraying/alchemy/internal/ffi.

///|
test "ffi record and json conversion roundtrip" {
  let obj = @ffi.ffi_obj_new()
  @ffi.ffi_obj_set(obj, "name", @ffi.js("alchemy"))
  @ffi.ffi_obj_set(obj, "count", @ffi.js(3))
  assert_eq(@ffi.ffi_has_key(obj, "name"), true)
  assert_eq(@ffi.ffi_has_key(obj, "missing"), false)
  let json = @ffi.ffi_js_to_json(obj)
  let rt = @ffi.ffi_json_to_js(json)
  assert_eq(@ffi.ffi_to_string(@ffi.ffi_get(rt, "name")), "alchemy")
  assert_eq(@ffi.ffi_to_int32(@ffi.ffi_get(rt, "count")), 3)
}

///|
test "ffi map and record helpers" {
  let m : Map[String, String] = Map::from_array([("a", "one"), ("b", "two")])
  let rec = @ffi.ffi_map_to_record(m, fn(v) { @ffi.js(v) })
  let back = @ffi.ffi_record_to_map(rec, @ffi.ffi_to_string)
  assert_eq(back.get("a"), Some("one"))
  assert_eq(back.get("b"), Some("two"))
}
