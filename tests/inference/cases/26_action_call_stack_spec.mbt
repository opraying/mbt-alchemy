// expect: ok

///|
fn case_ok() -> @Effect.Effect[
  @Alchemy.Output[Json, @Effect.NoEnv],
  @Effect.NoError,
  @Effect.Provided[@Alchemy.StackSpec],
] {
  let act : @Alchemy.ActionClass[Json, Json] = @Alchemy.ActionClass::create(
    "Inf.Run",
    fn(inp) { @Effect.succeed(inp) },
  )
  act.call("step", Json::object({}))
}
