// expect: error 4014 Expr Type Mismatch

///|
fn case_err() -> @Alchemy.Output[Array[Int32], @Effect.NoEnv] {
  let a : @Alchemy.Output[String, @Effect.NoEnv] = @Alchemy.Output::literal("a")
  @Alchemy.Output::all([a])
}
