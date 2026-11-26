// Runtime & surface tests for generated @Gcp package.

///|
async test "Gcp StorageBucket constructor, JSON props, and providers" {
  let cls : @Alchemy.ResourceClass[Json] = @Alchemy.ResourceClass::make(
    "GCP.Storage.Bucket",
  )
  let provider = @Gcp.Providers::unsafe_from_layer(
    @Alchemy.ProviderTag::succeed_json(
      cls,
      reconcile=fn(input) {
        @Effect.succeed(Json::object({ "name": Json::string(input.id()) }))
      },
      delete=fn(_) { @Effect.succeed(()) },
    ),
  )
  let prog : @Effect.Effect[
    String,
    @Effect.NoError,
    @Alchemy.StackEnv[@Gcp.Providers],
  ] = @Gcp.storage_bucket(
    "artifacts",
    bucket_name="gcp-artifacts",
    location="US",
    labels={ "team": "platform" },
  ).map(fn(b) {
    let _acl : @Effect.Effect[_, _, @Alchemy.StackEnv[@Gcp.Providers]] = @Gcp.storage_bucket_access_control(
      "acl",
      bucket_name="gcp-artifacts",
      entity="allUsers",
      role="READER",
    )
    b.logical_id()
  })
  let stack = @Alchemy.ConfiguredStack::create(
    "gcp-unit-stack",
    providers=provider,
    state=@State.in_memory(),
    prog,
  )
  let out = @Async.wait(@Engine.deploy(stack, stage="test"))
  assert_eq(out, "artifacts")
  let _l : @Effect.Layer[_, _, @Alchemy.StackEnv[@Gcp.Providers]] = @Gcp.artifact_registry_list_docker_images_http()
}
