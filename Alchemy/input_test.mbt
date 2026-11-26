// Boundary codec tests for `Input` traits and typed attribute decoders (Alchemy/input.mbt).

///|
extern "js" fn js_typeof(v : @ffi.Js) -> String = "(v) => Array.isArray(v) ? 'array' : (v === null ? 'null' : typeof v)"

///|
test "Input traits encode to the upstream JavaScript representation" {
  let s : &@Alchemy.StringInput = "bucket"
  assert_eq(js_typeof(@ffi.js(s.string_input())), "string")
  let n : &@Alchemy.NumberInput = 3
  assert_eq(@ffi.ffi_to_double(@ffi.js(n.number_input())), 3.0)
  let l : &@Alchemy.StringListInput = ["a", "b"]
  let raw_l = @ffi.js(l.string_list_input())
  // A MoonBit Array is a { buf, len } object; the encoded value must be a plain JS array.
  assert_eq(js_typeof(raw_l), "array")
  assert_eq(@ffi.ffi_js_to_str_array(raw_l), ["a", "b"])
  let m : &@Alchemy.StringMapInput = Map::from_array([("k", "v")])
  assert_eq(@ffi.ffi_to_str_map(@ffi.js(m.string_map_input())).get("k"), Some("v"))
  let j : &@Alchemy.JsonInput = Json::object({ "x": Json::number(1.0) })
  let raw_j = @ffi.js(j.json_input())
  assert_eq(js_typeof(raw_j), "object")
  assert_eq(@ffi.ffi_to_double(@ffi.ffi_get(raw_j, "x")), 1.0)
}

///|
test "ffi result decoders normalize nullish and array values" {
  assert_eq(@ffi.ffi_to_opt_string(@ffi.ffi_undefined()), None)
  assert_eq(@ffi.ffi_to_opt_string(@ffi.ffi_null()), None)
  assert_eq(@ffi.ffi_to_opt_string(@ffi.js("x")), Some("x"))
  assert_eq(@ffi.ffi_to_opt_bool(@ffi.js(false)), Some(false))
  assert_eq(@ffi.ffi_to_opt_bool(@ffi.ffi_null()), None)
  assert_eq(@ffi.ffi_to_opt_double(@ffi.js(2.5)), Some(2.5))
  assert_eq(@ffi.ffi_js_to_str_array(@ffi.ffi_undefined()), [])
}
