// Runtime & surface tests for generated @Docker package.

///|
async test "Docker Container declaration, ref, and build_cache_ref helper" {
  let cls : @Alchemy.ResourceClass[Json] = @Alchemy.ResourceClass::make(
    "Docker.Container",
  )
  let provider = @Docker.Providers::unsafe_from_layer(
    @Alchemy.ProviderTag::succeed_json(
      cls,
      reconcile=fn(input) {
        @Effect.succeed(
          Json::object({ "containerId": Json::string(input.id()) }),
        )
      },
      delete=fn(_) { @Effect.succeed(()) },
    ),
  )
  let prog : @Effect.Effect[
    String,
    @Effect.NoError,
    @Alchemy.StackEnv[@Docker.Providers],
  ] = @Docker.container("web", image=Json::string("nginx:alpine")).map(fn(c) {
    let _r : @Effect.Effect[_, _, @Alchemy.StackEnv[@Docker.Providers]] = @Docker.container_ref(
      "existing-web",
    )
    c.fqn()
  })
  let stack = @Alchemy.ConfiguredStack::create(
    "docker-unit-stack",
    providers=provider,
    state=@State.in_memory(),
    prog,
  )
  let fqn = @Async.wait(@Engine.deploy(stack, stage="test"))
  assert_eq(fqn, "web")
  // Individual provider layers need family services (`Credentials`, …) that only the bundle
  // supplies; the bundle itself needs nothing beyond `StackServices`.
  let _bundle : @Effect.Layer[@Docker.Providers, _, @Alchemy.StackServices] = @Docker.providers()
  let _cache : @Effect.Effect[_, _, @Alchemy.StackEnv[@Docker.Providers]] = @Docker.build_cache_ref(
    image_ref="ghcr.io/org/app:cache",
  )
}
