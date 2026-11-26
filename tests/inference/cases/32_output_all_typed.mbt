// expect: ok

///|
fn case_ok() -> @Alchemy.Output[Array[String], @Effect.NoEnv] {
  let a : @Alchemy.Output[String, @Effect.NoEnv] = @Alchemy.Output::literal("a")
  let b : @Alchemy.Output[String, @Effect.NoEnv] = @Alchemy.Output::literal("b")
  @Alchemy.Output::all([a, b])
}
