// expect: error 4014 Mismatch

///|
fn case_err() -> @Alchemy.Output[Int32, @Effect.NoEnv] {
  let lit : @Alchemy.Output[String, @Effect.NoEnv] = @Alchemy.Output::literal(
    "abc",
  )
  lit.map(fn(s : Int32) { s + 1 })
}
