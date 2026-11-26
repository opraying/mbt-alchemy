// Runtime & surface tests for generated @Cloudflare package.

///|
async test "Cloudflare R2Bucket constructor, Output attrs, and D1 layer" {
  let cls : @Alchemy.ResourceClass[Json] = @Alchemy.ResourceClass::make(
    "Cloudflare.R2.Bucket",
  )
  let deployed : Array[String] = []
  let provider = @Cloudflare.Providers::unsafe_from_layer(
    @Alchemy.ProviderTag::succeed_json(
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
    ),
  )
  let prog : @Effect.Effect[
    (String, Json),
    @Effect.NoError,
    @Alchemy.StackEnv[@Cloudflare.Providers],
  ] = @Cloudflare.r2_bucket(
    "uploads",
    name="my-uploads",
    public_access=false,
    storage_class="InfrequentAccess",
    location_hint="weur",
    force_destroy=true,
  ).map(fn(b) {
    let _out_ref : @Effect.Effect[
      _,
      _,
      @Alchemy.StackEnv[@Cloudflare.Providers],
    ] = @Cloudflare.r2_bucket_ref("existing")
    (b.fqn(), b.props_json())
  })
  let stack = @Alchemy.ConfiguredStack::create(
    "cf-unit-stack",
    providers=provider,
    state=@State.in_memory(),
    prog,
  )
  let (fqn, props) = @Async.wait(@Engine.deploy(stack, stage="test"))
  assert_eq(fqn, "uploads")
  // Literal-union props (`StorageClass`, `Location`) and props past the former
  // 10-argument cut-off (`force_destroy`) reach the upstream resource unchanged.
  guard props is Object(p) else { fail("props_json is not an object") }
  assert_eq(p.get("storageClass"), Some(Json::string("InfrequentAccess")))
  assert_eq(p.get("locationHint"), Some(Json::string("weur")))
  assert_eq(p.get("forceDestroy"), Some(Json::boolean(true)))
  assert_eq(p.get("publicAccess"), Some(Json::boolean(false)))
  assert_eq(deployed, ["uploads"])
  // Lazy layer & function helpers construct cleanly
  let _b_layer : @Effect.Layer[_, _, @Alchemy.StackEnv[@Cloudflare.Providers]] = @Cloudflare.d1_query_database_binding()
  // The local D1 layer needs CloudflareEnvironment + Credentials: `With[Providers, StackServices]`
  // takes them from the Cloudflare bundle and the rest from the stack.
  let _d1_layer : @Effect.Layer[
    _,
    _,
    @Alchemy.With[@Cloudflare.Providers, @Alchemy.StackServices],
  ] = @Cloudflare.d1_query_database_local()
  let _r2_evt : @Effect.Effect[_, _, @Alchemy.StackEnv[@Cloudflare.Providers]] = @Cloudflare.r2_bucket_event_notification(
    "notif",
    bucket_name="my-uploads",
    queue_id="q1",
    rules=Json::array([]),
  )
}

///|
async test "Cloudflare R2Bucket: Output from one resource wires into another's props" {
  let cls : @Alchemy.ResourceClass[Json] = @Alchemy.ResourceClass::make(
    "Cloudflare.R2.Bucket",
  )
  let seen : Map[String, Json] = Map([])
  let provider = @Cloudflare.Providers::unsafe_from_layer(
    @Alchemy.ProviderTag::succeed_json(
      cls,
      reconcile=fn(input) {
        seen[input.id()] = input.news_json()
        let name = match input.news_json() {
          Object(p) =>
            match p.get("name") {
              Some(String(s)) => s
              _ => input.id()
            }
          _ => input.id()
        }
        @Effect.succeed(
          Json::object({
            "bucketName": Json::string(name),
            "location": Json::string("WNAM"),
            "domains": Json::array([Json::string("cdn.example.com")]),
          }),
        )
      },
      delete=fn(_) { @Effect.succeed(()) },
    ),
  )
  let prog : @Effect.Effect[
    String,
    @Effect.NoError,
    @Alchemy.StackEnv[@Cloudflare.Providers],
  ] = @Effect.gen(g => {
    let primary = @Cloudflare.r2_bucket("primary", name="acme-primary").bind(g)
    // `bucket_name()` is an Output[String, _]: it coerces to `&StringInput` like a literal.
    let mirror = @Cloudflare.r2_bucket(
      "mirror",
      name=primary.bucket_name().map(fn(n) { n + "-mirror" }),
      public_access=false,
    ).bind(g)
    mirror.fqn()
  })
  let stack = @Alchemy.ConfiguredStack::create(
    "cf-wire-stack",
    providers=provider,
    state=@State.in_memory(),
    prog,
  )
  let fqn = @Async.wait(@Engine.deploy(stack, stage="test"))
  assert_eq(fqn, "mirror")
  // The mirror's provider saw the *resolved* upstream value, not an Output object.
  guard seen.get("mirror") is Some(Object(p)) else {
    fail("mirror was not reconciled")
  }
  assert_eq(p.get("name"), Some(Json::string("acme-primary-mirror")))
  assert_eq(p.get("publicAccess"), Some(Json::boolean(false)))
}
