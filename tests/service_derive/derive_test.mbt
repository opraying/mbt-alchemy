// Tests for scripts/gen-service.mjs @service and @env derive macros.

///|
async test "derived @service and @env satisfy multi-capability R bounds" {
  fn build_id() -> @Effect.Effect[String, @Effect.NoError, @Effect.Provided[@service_derive.DeployHooks]] {
    @service_derive.DeployHooks::format_fqn_("api/worker")
  }
  let layer = @service_derive.DeployHooks::layer_succeed({
    prefix: "prod",
    format_fqn: fn(s) { @Effect.succeed("prod/" + s) },
  })
  let res = @Async.wait(build_id().provide_layer(layer))
  assert_eq(res, "prod/api/worker")
}
