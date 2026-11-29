// Unit tests for opraying/alchemy/Alchemy core primitives.

///|
test "base32 RFC4648 encoding matches upstream" {
  assert_eq(@Alchemy.base32(b""), "")
  assert_eq(@Alchemy.base32(b"foobar"), "mzxw6ytboi")
}

///|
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

///|
test "RemovalMode and ProviderMode wire representations" {
  assert_eq(@Alchemy.RemovalMode::Retain.to_wire(), "retain")
  assert_eq(@Alchemy.RemovalMode::Destroy.to_wire(), "destroy")
  assert_eq(@Alchemy.RemovalMode::Protect.to_wire(), "protect")
  assert_eq(@Alchemy.ProviderMode::Live.to_wire(), "live")
  assert_eq(@Alchemy.ProviderMode::Local.to_wire(), "local")
}

///|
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
        Json::object({ "arn": Json::string("arn:test:" + id), "props": props }),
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

///|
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

///|
test "FQN, Diff, Tags, Output, and ProviderMode helpers match upstream" {
  assert_eq(@Alchemy.fqn_separator, "/")
  assert_eq(@Alchemy.encode_fqn("edge/sessions"), "edge__sessions")
  assert_eq(@Alchemy.decode_fqn("edge__sessions"), "edge/sessions")
  let (ns_parts, id) = @Alchemy.parse_fqn("a/b/leaf")
  assert_eq(ns_parts, ["a", "b"])
  assert_eq(id, "leaf")
  let ns = @Alchemy.namespace_from_path(["root", "child"])
  assert_eq(@Alchemy.namespace_to_path(ns), ["root", "child"])
  assert_true(@Alchemy.namespace_from_path([]) is None)
  let lit : @Alchemy.Output[String, @Effect.NoEnv] = @Alchemy.Output::literal(
    "hi",
  )
  let fake_res_obj : @ffi.Js = @ffi.ffi_obj_new()
  @ffi.ffi_obj_set(fake_res_obj, "FQN", @ffi.js("A"))
  let fake_res : @Alchemy.Resource[Json] = fake_res_obj.cast()
  let res_out : @Alchemy.Output[Json, @Effect.NoEnv] = @Alchemy.Output::of(
    fake_res,
  )
  assert_false(@Alchemy.has_outputs(lit))
  assert_true(@Alchemy.has_outputs(res_out))
  let _ : @Alchemy.Output[String, @Effect.NoEnv] = res_out.as_type()
  assert_true(
    @Alchemy.deep_equal_json_with(
      Json::object({ "a": Json::number(1.0), "b": Json::null() }),
      Json::object({ "a": Json::number(1.0) }),
      strip_nullish=true,
    ),
  )
  let b1 = Json::array([
    Json::object({ "sid": Json::string("b"), "data": Json::number(2.0) }),
    Json::object({ "sid": Json::string("a"), "data": Json::number(1.0) }),
    Json::object({ "sid": Json::string("a"), "data": Json::number(3.0) }),
  ])
  assert_true(
    @Alchemy.dedupe_bindings_json(b1) is Array([Object(_), Object(_)]),
  )
  let diffed = @Alchemy.diff_bindings_json(
    Json::array([
      Json::object({ "sid": Json::string("a"), "data": Json::number(1.0) }),
    ]),
    Json::array([
      Json::object({ "sid": Json::string("b"), "data": Json::number(2.0) }),
    ]),
  )
  assert_true(diffed is Array([Object(_), Object(_)]))
  assert_true(
    @Alchemy.stamped_mode(provider_mode=@Alchemy.Local) == @Alchemy.Local,
  )
  assert_true(
    @Alchemy.stamped_mode(
      attr=Json::object({ "id": Json::string("dev:local") }),
    ) ==
    @Alchemy.Local,
  )
  let tags = { "env": "prod", "alchemy::stack": "app" }
  assert_eq(@Alchemy.strip_internal_tags(tags), { "env": "prod" })
  assert_true(@Alchemy.has_tags({ "env": "prod" }, tags))
  assert_true(
    @Alchemy.create_tags_list_json({ "a": "1" }) is Array([Object(_)]),
  )
  assert_true(
    @Alchemy.diff_tags_json({ "a": "1" }, { "a": "2", "b": "3" }) is Object(_),
  )
}

///|
async test "evaluate_available_json, internal tags, instance id, and built-in resources work" {
  let fake_res_obj : @ffi.Js = @ffi.ffi_obj_new()
  @ffi.ffi_obj_set(fake_res_obj, "FQN", @ffi.js("Missing"))
  let fake_res : @Alchemy.Resource[Json] = fake_res_obj.cast()
  let res_out : @Alchemy.Output[Json, @Effect.NoEnv] = @Alchemy.Output::of(
    fake_res,
  )
  let lit_out : @Alchemy.Output[Int32, @Effect.NoEnv] = @Alchemy.Output::literal(
    42,
  )
  let unresolved = @Async.wait(
    res_out.evaluate_available_json(Json::object({})),
  )
  assert_true(unresolved is None)
  let resolved_res = @Async.wait(
    res_out.evaluate_available_json(
      Json::object({ "Missing": Json::object({ "ok": Json::boolean(true) }) }),
    ),
  )
  assert_true(resolved_res is Some(Object(_)))
  let resolved = @Async.wait(lit_out.evaluate_available_json(Json::object({})))
  assert_true(resolved is Some(Number(42.0, ..)))

  let stack_obj : @ffi.Js = @ffi.ffi_obj_new()
  @ffi.ffi_obj_set(stack_obj, "name", @ffi.js("mystack"))
  @ffi.ffi_obj_set(stack_obj, "stage", @ffi.js("dev"))
  let stack_tag : @Alchemy.StackSpec = stack_obj.cast()
  let raw_tags : @Effect.Effect[
    Map[String, String],
    @Effect.NoError,
    @Alchemy.StackEnv[@Effect.NoEnv],
  ] = @Alchemy.create_internal_tags("Res1")
  let provided_tags : @Effect.Effect[
    Map[String, String],
    @Effect.NoError,
    @Effect.NoEnv,
  ] = @Effect.unsafe_from_js(
    @ffi.ffi_provide_service(
      @ffi.ffi_provide_service(
        @ffi.js(raw_tags),
        @ffi.ffi_service_key_cached("Stack"),
        @ffi.js(stack_tag),
      ),
      @ffi.ffi_service_key_cached("Stage"),
      @ffi.js(@Alchemy.Stage::make("dev")),
    ),
  )
  let created_tags = @Async.wait(provided_tags)
  assert_eq(created_tags.get("alchemy::id"), Some("Res1"))

  let has_internal : @Effect.Effect[
    Bool,
    @Effect.NoError,
    @Alchemy.StackEnv[@Effect.NoEnv],
  ] = @Alchemy.has_alchemy_tags("Res1", created_tags)
  let check_internal : @Effect.Effect[Bool, @Effect.NoError, @Effect.NoEnv] = @Effect.unsafe_from_js(
    @ffi.ffi_provide_service(
      @ffi.ffi_provide_service(
        @ffi.js(has_internal),
        @ffi.ffi_service_key_cached("Stack"),
        @ffi.js(stack_tag),
      ),
      @ffi.ffi_service_key_cached("Stage"),
      @ffi.js(@Alchemy.Stage::make("dev")),
    ),
  )
  assert_true(@Async.wait(check_internal))

  let iid = @Async.wait(@Alchemy.generate_instance_id())
  assert_eq(iid.length(), 32)
  let r_cls = @Async.wait(@Alchemy.random_resource())
  let kp_cls = @Async.wait(@Alchemy.key_pair_resource())
  assert_eq(r_cls.type_name(), "Alchemy.Random")
  assert_eq(kp_cls.type_name(), "Alchemy.KeyPair")
  let empty_cols = @Alchemy.ProviderCollection::empty()
  let missing : @Alchemy.ProviderService[Json]? = empty_cols.get_provider(
    "Cloudflare.Missing",
  )
  assert_true(missing is None)
}
