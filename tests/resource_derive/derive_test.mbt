// Tests for scripts/gen-resource.mjs derive macro.

///|
async test "derived @resource struct encodes props and deploys cleanly" {
  let cls = @resource_derive.asset_bucket_class()
  assert_eq(cls.type_name(), "Custom.AssetBucket")
  let props : @resource_derive.AssetBucketProps = {
    name: "static-media",
    public_read: Some(true),
    tags: Some({ "env": "prod" }),
  }
  let j = props.to_json()
  assert_eq(
    j,
    Json::object({
      "name": Json::string("static-media"),
      "publicRead": Json::boolean(true),
      "tags": Json::object({ "env": Json::string("prod") }),
    }),
  )
  let provider = @Alchemy.ProviderTag::succeed_json(
    cls,
    reconcile=fn(input) {
      @Effect.succeed(
        Json::object({ "bucket": Json::string(input.id()), "props": input.news_json() }),
      )
    },
    delete=fn(_) { @Effect.succeed(()) },
  )
  let prog : @Effect.Effect[
    String,
    @Effect.NoError,
    @Alchemy.StackEnv[@Effect.Provided[@Alchemy.ProviderOf[Json]]],
  ] = @resource_derive.asset_bucket("media", props).map(fn(r) { r.fqn() })
  let stack = @Alchemy.ConfiguredStack::create(
    "res-derive-stack",
    providers=provider,
    state=@State.in_memory(),
    prog,
  )
  let out = @Async.wait(@Engine.deploy(stack, stage="test"))
  assert_eq(out, "media")
}