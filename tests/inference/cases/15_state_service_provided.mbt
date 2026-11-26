// expect: ok

///|
fn case_ok() -> @Effect.Effect[
  String,
  @State.StateStoreError,
  @Effect.Provided[@State.State],
] {
  @State.state_service().map(fn(s) { s.id() })
}
