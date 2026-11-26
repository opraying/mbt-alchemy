// expect: error 4018 does not implement trait @opraying/alchemy/Alchemy.HasStack

///|
fn case_err() -> @Effect.Effect[String, @Effect.NoError, @Effect.NoEnv] {
  @Alchemy.stack_name()
}
