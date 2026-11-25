// Runtime & surface tests for generated @Docker package.

///|
async test "Docker Container declaration, ref, and build_cache_ref helper" {
  let cls : @Alchemy.ResourceClass[Json] = @Alchemy.ResourceClass::make(
    "Docker.Container",
  )
  let provider = @Alchemy.ProviderTag::succeed_json(
    cls,
    reconcile=fn(input) {
      @Effect.succeed(Json::object({ "containerId": Json::string(input.id()) }))
    },
    delete=fn(_) { @Effect.succeed(()) },
  )
  let prog : @Effect.Effect[
    String,
    @Effect.NoError,
    @Effect.Provided[@Alchemy.StackSpec],
  ] = @Docker.container("web", image=Json::string("nginx:alpine")).map(fn(c) {
    let _r = @Docker.container_ref("existing-web")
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
  let _prov = @Docker.container_provider()
  let _cache = @Docker.build_cache_ref(image_ref="ghcr.io/org/app:cache")
}
