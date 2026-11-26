///|
suberror AsyncBridgeError {
  Boom(String)
}

///|
async test "Async wait and from_async roundtrip" {
  let eff : @Effect.Effect[Int32, AsyncBridgeError, @Effect.NoEnv] = @Effect.succeed(
    42,
  )
  assert_eq(@Async.wait(eff), 42)
  let async_eff : @Effect.Effect[String, AsyncBridgeError, @Effect.NoEnv] = @Async.from_async_map(
    async fn() {
      @async.pause()
      "ok"
    },
    fn(e) { AsyncBridgeError::Boom(e.to_string()) },
  )
  assert_eq(@Async.wait(async_eff), "ok")
}
