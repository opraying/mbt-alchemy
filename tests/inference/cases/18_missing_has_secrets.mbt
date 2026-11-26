// expect: error 4018 does not implement trait @opraying/alchemy/Alchemy.HasStage

///|
fn case_err() -> @Effect.Effect[@Alchemy.Stage, @Effect.NoError, @Effect.NoEnv] {
  @Alchemy.stage()
}
