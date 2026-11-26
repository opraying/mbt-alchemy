// expect: ok

///|
fn[R : @Alchemy.HasStack + @State.HasState] case_ok() -> @Effect.Effect[
  (String, String),
  @State.StateStoreError,
  R,
] {
  @Effect.gen(g => {
    let sname = @Alchemy.stack_name().from_infallible().bind(g)
    let svc = @State.state_service().bind(g)
    (sname, svc.id())
  })
}
