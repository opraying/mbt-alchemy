// Integration tests covering Plan::make, deploy, noop/update/delete, and drift detection.

///|
async test "Engine full lifecycle: create, noop, update, and destroy" {
  let cls : @Alchemy.ResourceClass[Json] = @Alchemy.ResourceClass::make(
    "Engine.Box",
  )
  let live_store : Map[String, Json] = Map([])
  let provider = @Alchemy.ProviderTag::succeed_json(
    cls,
    reconcile=fn(input) {
      let id = input.id()
      let props = input.news_json()
      let attrs = Json::object({ "id": Json::string(id), "props": props })
      live_store[id] = attrs
      @Effect.succeed(attrs)
    },
    delete=fn(input) {
      live_store.remove(input.id())
      @Effect.succeed(())
    },
    read=fn(input) { @Effect.succeed(live_store.get(input.id())) },
  )
  let shared_state = @State.in_memory()
  let make_stack = fn(size : Double) {
    let prog : @Effect.Effect[
      Json,
      @Effect.NoError,
      @Alchemy.StackEnv[@Effect.Provided[@Alchemy.ProviderOf[Json]]],
    ] = cls
      .create_json("box1", Json::object({ "size": Json::number(size) }))
      .map(fn(res) { Json::object({ "fqn": Json::string(res.fqn()) }) })
    @Alchemy.ConfiguredStack::create(
      "engine-test-stack",
      providers=provider,
      state=shared_state,
      prog,
    )
  }
  let s1 = make_stack(1.0)
  let out1 : Json = @Async.wait(@Engine.deploy(s1, stage="test"))
  assert_eq(out1, Json::object({ "fqn": Json::string("box1") }))
  assert_eq(live_store.length(), 1)

  // Second deploy updates props and preserves live store
  let out2 : Json = @Async.wait(@Engine.deploy(make_stack(2.0), stage="test"))
  assert_eq(out2, Json::object({ "fqn": Json::string("box1") }))
  assert_eq(
    live_store.get("box1"),
    Some(
      Json::object({
        "id": Json::string("box1"),
        "props": Json::object({ "size": Json::number(2.0) }),
      }),
    ),
  )

  // Inspect drift directly under provided state + provider
  let raw_drift : @Effect.Effect[
    Map[String, @Engine.DriftResourceResult],
    @Engine.EngineError,
    @Effect.NoEnv,
  ] = @Engine.drift_detect("engine-test-stack", "test")
  let drift_eff : @Effect.Effect[
    Map[String, @Engine.DriftResourceResult],
    @Engine.EngineError,
    @Effect.NoEnv,
  ] = @Effect.unsafe_from_js(
    @ffi.ffi_provide_layer(
      @ffi.js(raw_drift),
      @ffi.ffi_layer_merge2(@ffi.js(provider), @ffi.js(shared_state)),
    ),
  )
  let drift_res = @Async.wait(drift_eff)
  assert_eq(drift_res.get("box1").map(fn(d) { d.action }), Some("unchanged"))

  // Destroy cleans live store
  @Async.wait(@Engine.destroy(s1, stage="test"))
  assert_eq(live_store.length(), 0)
}

///|
async test "Engine Action, renamed_id migration, and retain removal policy" {
  let cls : @Alchemy.ResourceClass[Json] = @Alchemy.ResourceClass::make(
    "Engine.Item",
  )
  let deleted : Array[String] = []
  let provider = @Alchemy.ProviderTag::succeed_json(
    cls,
    reconcile=fn(input) {
      @Effect.succeed(Json::object({ "id": Json::string(input.id()) }))
    },
    delete=fn(input) {
      deleted.push(input.id())
      @Effect.succeed(())
    },
  )
  let state = @State.in_memory()
  let ran : Ref[Int32] = Ref(0)
  let act : @Alchemy.ActionClass[Json, Json] = @Alchemy.ActionClass::create(
    "Engine.Bump",
    fn(inp) {
      ran.val = ran.val + 1
      @Effect.succeed(inp)
    },
  )

  let s_v1 = @Alchemy.ConfiguredStack::create(
    "policy-stack",
    providers=provider,
    state~,
    @Alchemy.retain(
      cls.create_json("oldItem", Json::object({ "v": Json::number(1.0) })),
    ).flat_map(fn(_res) {
      act
      .call("step", Json::object({ "count": Json::number(1.0) }))
      .map(fn(_out) { Json::object({ "stage": Json::string("v1") }) })
    }),
  )
  let _ = @Async.wait(@Engine.deploy(s_v1, stage="dev"))
  assert_eq(ran.val, 1)

  // Rename oldItem -> newItem and keep retain policy: destroy skips delete callback
  let s_v2 = @Alchemy.ConfiguredStack::create(
    "policy-stack",
    providers=provider,
    state~,
    @Alchemy.retain(
      @Alchemy.renamed_id(
        cls.create_json("newItem", Json::object({ "v": Json::number(1.0) })),
        "oldItem",
      ),
    ).map(fn(res) { Json::object({ "fqn": Json::string(res.fqn()) }) }),
  )
  let out_v2 : Json = @Async.wait(@Engine.deploy(s_v2, stage="dev"))
  assert_eq(out_v2, Json::object({ "fqn": Json::string("newItem") }))
  assert_eq(deleted.length(), 0)

  @Async.wait(@Engine.destroy(s_v2, stage="dev"))
  assert_eq(deleted.length(), 0)
}

///|
async test "alchemy_phase, is_alchemy_dev, and apply_and_render work" {
  let phase = @Async.wait(@Engine.alchemy_phase())
  assert_eq(phase.to_wire(), "plan")
  assert_false(@Async.wait(@Engine.is_alchemy_dev()))
  let stack_obj : @ffi.Js = @ffi.ffi_obj_new()
  @ffi.ffi_obj_set(stack_obj, "name", @ffi.js("render-empty"))
  @ffi.ffi_obj_set(stack_obj, "stage", @ffi.js("dev"))
  let stack_tag : @Alchemy.StackSpec = stack_obj.cast()
  let mem : @Effect.Layer[
    @Effect.Provided[@State.State],
    @Engine.EngineError,
    @Effect.NoEnv,
  ] = @State.in_memory().map_error(fn(e) {
    @Engine.EngineError::StateStore(message=e.message(), inner=e)
  })
  let (_, p) = @Async.wait(
    @Engine.drift_plan("render-empty", "dev").provide_layer(mem),
  )
  let raw_apply : @Effect.Effect[Unit, @Engine.EngineError, @Effect.NoEnv] = @Engine.apply_and_render(
    p,
  )
  let provided : @Effect.Effect[
    Unit,
    @Engine.EngineError,
    @Effect.Provided[@State.State],
  ] = @Effect.unsafe_from_js(
    @ffi.ffi_provide_service(
      @ffi.ffi_provide_service(
        @ffi.js(raw_apply),
        @ffi.ffi_service_key_cached("Stack"),
        @ffi.js(stack_tag),
      ),
      @ffi.ffi_service_key_cached("Stage"),
      @ffi.js(@Alchemy.Stage::make("dev")),
    ),
  )
  @Async.wait(provided.provide_layer(mem))
}
