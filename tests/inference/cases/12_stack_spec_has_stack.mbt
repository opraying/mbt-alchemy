// expect: ok

///|
fn[R : @Alchemy.HasStack] case_ok() -> @Effect.Effect[
  String,
  @Effect.NoError,
  R,
] {
  @Alchemy.stack().map(fn(s) { s.stage() })
}
