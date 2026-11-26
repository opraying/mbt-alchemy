// expect: error 4018 does not implement trait @opraying/alchemy/Alchemy.HasStack

///|
fn[R : @State.HasState] case_err() -> @Effect.Effect[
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
