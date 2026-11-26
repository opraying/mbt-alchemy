// Runtime tests for generated @Neon package resources.

///|
async test "Neon Project resource deploy and props inspection" {
  let cls : @Alchemy.ResourceClass[Json] = @Alchemy.ResourceClass::make(
    "Neon.Project",
  )
  let provider = @Neon.Providers::unsafe_from_layer(
    @Alchemy.ProviderTag::succeed_json(
      cls,
      reconcile=fn(input) {
        @Effect.succeed(Json::object({ "projectId": Json::string(input.id()) }))
      },
      delete=fn(_) { @Effect.succeed(()) },
    ),
  )
  let prog : @Effect.Effect[
    String,
    @Effect.NoError,
    @Alchemy.StackEnv[@Neon.Providers],
  ] = @Neon.project("main-db", name="analytics").map(fn(p) {
    let _gw : @Effect.Effect[_, _, @Alchemy.StackEnv[@Neon.Providers]] = @Neon.ai_gateway(
      id="gw",
      props=Json::object({}),
    )
    p.fqn()
  })
  let stack = @Alchemy.ConfiguredStack::create(
    "neon-unit-stack",
    providers=provider,
    state=@State.in_memory(),
    prog,
  )
  let fqn = @Async.wait(@Engine.deploy(stack, stage="test"))
  assert_eq(fqn, "main-db")
}
