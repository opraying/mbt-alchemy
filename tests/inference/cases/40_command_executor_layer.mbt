// expect: ok

///|
fn case_ok() -> @Effect.Layer[
  @Effect.Provided[@Command.CommandExecutor],
  @Command.CommandError,
  @Effect.NoEnv,
] {
  @Command.executor_live()
}
