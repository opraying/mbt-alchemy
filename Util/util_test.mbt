// Unit tests for opraying/alchemy/Util.

///|
async test "Util dedent, camel_case_key, stable_stringify, and sha256" {
  let raw =
    #|    hello
    #|      world
  let s = @Util.dedent(raw)
  assert_eq(s, "hello\n  world")
  assert_eq(@Util.camel_case_key("max_retry_attempts"), "maxRetryAttempts")
  let a = @Util.stable_stringify(
    Json::object({ "b": Json::number(2.0), "a": Json::number(1.0) }),
  )
  let b = @Util.stable_stringify(
    Json::object({ "a": Json::number(1.0), "b": Json::number(2.0) }),
  )
  assert_eq(a, b)
  let digest = @Async.wait(@Util.sha256("alchemy"))
  assert_eq(digest.length(), 64)
}
