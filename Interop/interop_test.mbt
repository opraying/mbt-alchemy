///|
suberror InteropSampleError {
  Custom(String)
}

///|
async test "Interop json roundtrip and alchemy predicates" {
  let j = Json::object({
    "bucket": Json::string("assets"),
    "count": Json::number(2.0),
  })
  let js_obj : @Effect.Effect[Json, InteropSampleError, @Effect.NoEnv] = @Effect.sync(fn() {
      let raw : Json = @Interop.from_json(j)
      @Interop.to_json(raw)
    },
  )
  let decoded = @Async.wait(js_obj)
  assert_eq(decoded, j)
  assert_eq(@Interop.is_resource(decoded), false)
  assert_eq(@Interop.is_output(decoded), false)
  assert_eq(@Interop.is_action(decoded), false)
  let err = InteropSampleError::Custom("boom")
  assert_true(err is Custom(_))
  let t1 = @Interop.error_tag("Custom", fields=["msg"])
  assert_eq(t1.tag, "Custom")
  assert_eq(t1.fields, ["msg"])
  let t2 = @Interop.error_tag("Empty")
  assert_eq(t2.tag, "Empty")
  assert_eq(t2.fields, [])
}
