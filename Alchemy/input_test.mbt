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
  assert_eq(
    @ffi.ffi_to_str_map(@ffi.js(m.string_map_input())).get("k"),
    Some("v"),
  )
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

///|
async test "Output zip, zip_with, concat and + combine resolved values" {
  let a : @Alchemy.Output[String, @Effect.NoEnv] = @Alchemy.Output::literal(
    "acme",
  )
  let b : @Alchemy.Output[Double, @Effect.NoEnv] = @Alchemy.Output::literal(2.0)
  async fn eval(o : @Alchemy.Output[Json, @Effect.NoEnv]) -> Json {
    let e : @Effect.Effect[Json, @Alchemy.AlchemyError, @Effect.NoEnv] = o.evaluate_json(
      Json::object({}),
    )
    @Async.wait(e)
  }
  // Regression: `Output::all` used to call upstream `all()` with no arguments.
  let all = @Alchemy.Output::all([a, a]).map(xs => Json::string(xs.join(",")))
  assert_eq(eval(all), Json::string("acme,acme"))
  let zipped = a.zip_with(b, fn(s, n) { Json::string(s + ":" + n.to_string()) })
  assert_eq(eval(zipped), Json::string("acme:2"))
  let joined = @Alchemy.Output::concat([
    a,
    @Alchemy.Output::literal("-"),
    a + @Alchemy.Output::literal("!"),
  ])
  assert_eq(eval(joined.map(s => Json::string(s))), Json::string("acme-acme!"))
  assert_eq(eval((b + b).map(n => Json::number(n))), Json::number(4.0))
  let pair = a.zip(b).map(fn(p) { Json::string(p.0 + p.1.to_string()) })
  assert_eq(eval(pair), Json::string("acme2"))
}
