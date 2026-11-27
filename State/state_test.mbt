// In-memory and local State tests for opraying/alchemy/State.

///|
async test "State in_memory CRUD and outputs" {
  let program : @Effect.Effect[
    (String, Int32, Json?, Json?),
    @State.StateStoreError,
    @Effect.Provided[@State.State],
  ] = @State.state_service().flat_map(fn(svc) {
    let id = svc.id()
    svc
    .get_version()
    .flat_map(fn(ver) {
      svc
      .set_json(
        "test-stack",
        "dev",
        "bucket",
        Json::object({
          "status": Json::string("created"),
          "arn": Json::string("arn:1"),
        }),
      )
      .flat_map(fn(_) {
        svc
        .set_output(
          "test-stack",
          "dev",
          Json::object({ "url": Json::string("https://x") }),
        )
        .flat_map(fn(_) {
          svc
          .get_json("test-stack", "dev", "bucket")
          .flat_map(fn(row) {
            svc
            .get_output("test-stack", "dev")
            .map(fn(out) { (id, ver, row, out) })
          })
        })
      })
    })
  })
  let provided : @Effect.Effect[
    (String, Int32, Json?, Json?),
    @State.StateStoreError,
    @Effect.NoEnv,
  ] = program.provide_layer(@State.in_memory())
  let (id, ver, row, out) = @Async.wait(provided)
  assert_eq(id, "inmemory")
  assert_true(ver >= 1)
  assert_true(row is Some(_))
  assert_eq(out, Some(Json::object({ "url": Json::string("https://x") })))
}

///|
async test "in_memory_service, sync_state, export_state, tree helpers, and predicates work" {
  let init = Json::object({
    "mystack": Json::object({
      "dev": Json::object({
        "ResA": Json::object({
          "kind": Json::string("resource"),
          "fqn": Json::string("ResA"),
          "type": Json::string("Test.Res"),
          "status": Json::string("replaced"),
          "props": Json::object({}),
          "attr": Json::object({ "ok": Json::boolean(true) }),
        }),
      }),
    }),
  })
  let s1 = @Async.wait(@State.in_memory_service(initial_state=init))
  let s2 = @Async.wait(@State.in_memory_service())
  @Async.wait(@State.sync_state(s1, s2, stacks=["mystack"]))
  assert_eq(@Async.wait(s2.list("mystack", "dev")), ["ResA"])
  let replaced = @Async.wait(s2.get_replaced_resources("mystack", "dev"))
  assert_eq(replaced.length(), 1)
  assert_true(@State.is_resource_state(replaced[0]))
  assert_false(@State.is_action_state(replaced[0]))

  let mem = @State.in_memory(initial_state=init)
  let stages = @Async.wait(
    @State.all_stages(stack="mystack").provide_layer(mem),
  )
  assert_eq(stages, [("mystack", "dev")])
  let exported = @Async.wait(
    @State.export_state(stack="mystack", stage="dev").provide_layer(mem),
  )
  assert_eq(exported.length(), 1)
  assert_eq(exported[0].fqn, "ResA")
  let paths = @Async.wait(
    @State.list_state(path="mystack", recursive=true).provide_layer(mem),
  )
  assert_true(paths.contains("mystack/dev/ResA"))
  let entries = @Async.wait(
    @State.read_state(path="mystack/dev/ResA").provide_layer(mem),
  )
  assert_eq(entries.length(), 1)
  assert_eq(entries[0].kind, "resource")
  let deleted = @Async.wait(
    @State.delete_state("mystack/dev/ResA").provide_layer(mem),
  )
  assert_eq(deleted, ["mystack/dev/ResA"])
}
