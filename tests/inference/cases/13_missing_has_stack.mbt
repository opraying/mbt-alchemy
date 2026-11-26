// expect: error 4018 does not implement trait @opraying/alchemy/Alchemy.HasStack

///|
fn[R] case_err() -> @Effect.Effect[String, @Effect.NoError, R] {
  @Alchemy.stack_name()
}
