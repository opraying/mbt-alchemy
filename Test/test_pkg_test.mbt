// Runtime tests for generated @Test package helpers.

///|
async test "Test default_stage resolves stage string" {
  let st = @Async.wait(@Test.default_stage())
  assert_true(st != Json::null())
  let _cap = @Test.capture_resource_log(fqn="my-res")
}
