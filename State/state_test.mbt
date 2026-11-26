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
