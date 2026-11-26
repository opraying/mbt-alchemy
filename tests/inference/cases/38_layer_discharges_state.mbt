// expect: ok

///|
fn case_ok(
  l : @Effect.Layer[
    @Effect.Provided[@State.State],
    @State.StateStoreError,
    @Effect.NoEnv,
  ],
) -> @Effect.Effect[Array[String], @State.StateStoreError, @Effect.NoEnv] {
  @State.state_service()
  .flat_map(fn(svc) { svc.list_stacks() })
  .provide_layer(l)
}
