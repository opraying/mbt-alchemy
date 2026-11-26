// Runtime tests for generated @Test package helpers.

///|
async test "Test default_stage resolves stage string" {
  let st = @Async.wait(@Test.default_stage())
  assert_true(st != "")
  let _cap : @Effect.Effect[_, _, @Alchemy.StackServices] = @Test.capture_resource_log(
    fqn="my-res",
  )
}
