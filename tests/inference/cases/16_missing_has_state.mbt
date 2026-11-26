// expect: error 4018 does not implement trait @opraying/alchemy/State.HasState

///|
fn case_err() -> @Effect.Effect[String, @State.StateStoreError, @Effect.NoEnv] {
  @State.state_service().map(fn(s) { s.id() })
}
