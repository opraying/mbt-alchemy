// Unit tests for opraying/alchemy/Alchemy core primitives.

test "base32 RFC4648 encoding matches upstream" {
  assert_eq(@Alchemy.base32(b""), "")
  assert_eq(@Alchemy.base32(b"foobar"), "mzxw6ytboi")
}

test "DiffAction JSON roundtrip and deep_equal" {
  let d1 = @Alchemy.DiffAction::Update(stables=["name", "arn"])
  assert_eq(@Alchemy.DiffAction::from_json(d1.to_json()), Some(d1))
  let d2 = @Alchemy.DiffAction::Replace(delete_first=true)
  assert_eq(@Alchemy.DiffAction::from_json(d2.to_json()), Some(d2))
  assert_eq(@Alchemy.deep_equal(123, 123), true)
  assert_eq(@Alchemy.deep_equal(123, 456), false)
  assert_eq(
    @Alchemy.deep_equal_json(
      Json::array([Json::number(1.0), Json::number(2.0)]),
      Json::array([Json::number(1.0), Json::number(2.0)]),
    ),
    true,
  )
  assert_eq(
    @Alchemy.deep_equal_json(
      Json::array([Json::number(1.0), Json::number(2.0)]),
      Json::array([Json::number(1.0), Json::number(3.0)]),
    ),
    false,
  )
  assert_eq(
    @Alchemy.is_resolved(Json::object({ "k": Json::string("v") })),
    true,
  )
}

test "RemovalMode and ProviderMode wire representations" {
  assert_eq(@Alchemy.RemovalMode::Retain.to_wire(), "retain")
  assert_eq(@Alchemy.RemovalMode::Destroy.to_wire(), "destroy")
  assert_eq(@Alchemy.RemovalMode::Protect.to_wire(), "protect")
  assert_eq(@Alchemy.ProviderMode::Live.to_wire(), "live")
  assert_eq(@Alchemy.ProviderMode::Local.to_wire(), "local")
}

async test "Namespace, Stage, and Resource creation in Stack" {
  let widget_cls : @Alchemy.ResourceClass[Json] = @Alchemy.ResourceClass::make(
    "Test.Widget",
  )
  assert_eq(widget_cls.type_name(), "Test.Widget")
  let widget_provider = @Alchemy.ProviderTag::succeed_json(
    widget_cls,
    reconcile=fn(input) {
      let id = input.id()
      let _ = input.fqn()
      let _ = input.instance_id()
      let props = input.news_json()
      @Effect.succeed(
        Json::object({
          "arn": Json::string("arn:test:" + id),
          "props": props,
        }),
      )
    },
    delete=fn(_input) { @Effect.succeed(()) },
  )
  let action_cls : @Alchemy.ActionClass[Json, Json] = @Alchemy.ActionClass::create(
    "Test.Echo",
    fn(inp) { @Effect.succeed(inp) },
  )
  let checked : Ref[(String, String, Bool, Bool, Array[String], Array[String])] = Ref(
    ("", "", false, false, [], []),
  )
  let prog : @Effect.Effect[
    Json,
    @Effect.NoError,
    @Alchemy.StackEnv[@Effect.Provided[@Alchemy.ProviderOf[Json]]],
  ] = @Alchemy.namespace_push(
    "App",
    widget_cls
    .create_json("w1", Json::object({ "size": Json::number(1.0) }))
    .flat_map(fn(w) {
      let out_arn : @Alchemy.Output[String, @Effect.NoEnv] = w.attr("arn")
      let mapped = out_arn.map(fn(s) { s + "/v1" })
      let up = mapped.upstream_fqns()
      action_cls
      .call("echo1", Json::object({ "ok": Json::boolean(true) }))
      .map(fn(act_out) {
        checked.val = (
          w.fqn(),
          w.logical_id(),
          @Alchemy.is_resource(w),
          @Alchemy.is_output(mapped),
          up,
          act_out.upstream_fqns(),
        )
        Json::object({ "fqn": Json::string(w.fqn()) })
      })
    }),
  )
  let stack_def = @Alchemy.ConfiguredStack::create(
    "unit-stack",
    providers=widget_provider,
    state=@State.in_memory(),
    prog,
  )
  assert_eq(stack_def.stack_name(), "unit-stack")
  let env_layer : @Effect.Layer[
    (
      @Effect.Provided[@Alchemy.Stage],
      @Effect.Provided[@Alchemy.AlchemyContext],
    ),
    @Alchemy.AlchemyError,
    @Effect.NoEnv,
  ] = @Effect.Layer::merge2(
    @Alchemy.Stage::layer("test"),
    @Alchemy.AlchemyContext::layer(),
    fn(s, c) { (s, c) },
  ).map_error(fn(_) {
    @Alchemy.AlchemyError::InvalidSelection(message="unreachable")
  })
  let compiled = @Async.wait(
    @Alchemy.scoped(stack_def.as_effect()).provide_layer(env_layer),
  )
  let (fqn, logical_id, is_res, is_out, up, act_up) = checked.val
  assert_eq(fqn, "App/w1")
  assert_eq(logical_id, "w1")
  assert_eq(is_res, true)
  assert_eq(is_out, true)
  assert_eq(up, ["App/w1"])
  assert_eq(act_up, ["App/echo1"])
  assert_eq(compiled.name(), "unit-stack")
  assert_eq(compiled.stage(), "test")
  assert_eq(compiled.resource_fqns(), ["App/w1"])
  assert_eq(compiled.action_fqns(), ["App/echo1"])
}

async test "PhysicalName lazy helper builds deterministic DNS name" {
  let res_ctx : @ffi.Js = @ffi.ffi_obj_new()
  @ffi.ffi_obj_set(res_ctx, "logicalId", @ffi.js("Bucket"))
  @ffi.ffi_obj_set(res_ctx, "fqn", @ffi.js("Bucket"))
  @ffi.ffi_obj_set(
    res_ctx,
    "instanceId",
    @ffi.js("00112233445566778899aabbccddeeff"),
  )
  @ffi.ffi_obj_set(res_ctx, "type", @ffi.js("Test.Bucket"))
  let stack_obj : @ffi.Js = @ffi.ffi_obj_new()
  @ffi.ffi_obj_set(stack_obj, "name", @ffi.js("mystack"))
  @ffi.ffi_obj_set(stack_obj, "stage", @ffi.js("dev"))
  let stack_tag : @Alchemy.StackSpec = stack_obj.cast()
  let rc_tag : @Alchemy.ResourceContext = res_ctx.cast()
  let raw_pn : @Effect.Effect[String, @Effect.NoError, @Effect.NoEnv] = @Alchemy.create_physical_name(
    "Bucket",
    lowercase=true,
  )
  let eff : @Effect.Effect[String, @Effect.NoError, @Effect.NoEnv] = @Effect.unsafe_from_js(
    @ffi.ffi_provide_service(
      @ffi.ffi_provide_service(
        @ffi.ffi_provide_service(
          @ffi.js(raw_pn),
          @ffi.ffi_service_key_cached("Stack"),
          @ffi.js(stack_tag),
        ),
        @ffi.ffi_service_key_cached("Stage"),
        @ffi.js(@Alchemy.Stage::make("dev")),
      ),
      @ffi.ffi_service_key_cached("ResourceContext"),
      @ffi.js(rc_tag),
    ),
  )
  let name = @Async.wait(eff)
  assert_true(name.has_prefix("mystack-bucket-dev-"))
}