// Runtime & surface tests for generated @Cloudflare package.

///|
async test "Cloudflare R2Bucket constructor, Output attrs, and D1 layer" {
  let cls : @Alchemy.ResourceClass[Json] = @Alchemy.ResourceClass::make(
    "Cloudflare.R2.Bucket",
  )
  let deployed : Array[String] = []
  let provider = @Alchemy.ProviderTag::succeed_json(
    cls,
    reconcile=fn(input) {
      deployed.push(input.id())
      @Effect.succeed(
        Json::object({
          "bucketName": Json::string("my-uploads"),
          "location": Json::string("WNAM"),
        }),
      )
    },
    delete=fn(_) { @Effect.succeed(()) },
  )
  let prog : @Effect.Effect[
    (String, Json),
    @Effect.NoError,
    @Effect.Provided[@Alchemy.StackSpec],
  ] = @Cloudflare.r2_bucket("uploads", name="my-uploads", public_access=false).map(
    fn(b) {
      let _out_ref = @Cloudflare.r2_bucket_ref("existing")
      (b.fqn(), b.props_json())
    },
  )
  let stack = @Alchemy.ConfiguredStack::create(
    "cf-unit-stack",
    providers=provider,
    state=@State.in_memory(),
    prog,
  )
  let (fqn, _props) = @Async.wait(@Engine.deploy(stack, stage="test"))
  assert_eq(fqn, "uploads")
  assert_eq(deployed, ["uploads"])
  // Lazy layer & function helpers construct cleanly
  let _b_layer = @Cloudflare.d1_query_database_binding()
  let _d1_layer = @Cloudflare.d1_query_database_local()
  let _r2_evt = @Cloudflare.r2_bucket_event_notification(
    "notif",
    bucket_name="my-uploads",
    queue_id="q1",
    rules=Json::array([]),
  )
}
