// Runtime & surface tests for generated @GitHub package.

///|
async test "GitHub Repository resource deploy and provider layers" {
  let cls : @Alchemy.ResourceClass[Json] = @Alchemy.ResourceClass::make(
    "GitHub.Repository",
  )
  let provider = @GitHub.Providers::unsafe_from_layer(
    @Alchemy.ProviderTag::succeed_json(
      cls,
      reconcile=fn(input) {
        @Effect.succeed(
          Json::object({
            "fullName": Json::string("acme/" + input.id()),
            "htmlUrl": Json::string("https://github.com/acme/" + input.id()),
          }),
        )
      },
      delete=fn(_) { @Effect.succeed(()) },
    ),
  )
  let prog : @Effect.Effect[
    (String, String),
    @Effect.NoError,
    @Alchemy.StackEnv[@GitHub.Providers],
  ] = @GitHub.repository(
    "app-repo",
    owner="acme",
    name="app-repo",
    description="MoonBit Alchemy test repo",
    visibility="private",
  ).map(fn(r) {
    let _url : @Alchemy.Output[String, @Effect.NoEnv] = r
      .as_resource()
      .attr("htmlUrl")
    (r.fqn(), r.logical_id())
  })
  let stack = @Alchemy.ConfiguredStack::create(
    "gh-unit-stack",
    providers=provider,
    state=@State.in_memory(),
    prog,
  )
  let (fqn, lid) = @Async.wait(@Engine.deploy(stack, stage="test"))
  assert_eq(fqn, "app-repo")
  assert_eq(lid, "app-repo")
}
