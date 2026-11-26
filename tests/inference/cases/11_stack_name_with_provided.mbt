// expect: ok

///|
fn case_ok() -> @Effect.Effect[
  String,
  @Effect.NoError,
  @Effect.Provided[@Alchemy.StackSpec],
] {
  @Alchemy.stack_name()
}
