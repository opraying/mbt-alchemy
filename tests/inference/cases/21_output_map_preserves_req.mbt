// expect: ok

///|
fn case_ok() -> @Alchemy.Output[Int32, @Effect.NoEnv] {
  let lit : @Alchemy.Output[String, @Effect.NoEnv] = @Alchemy.Output::literal(
    "abc",
  )
  lit.map(fn(s) { s.length() })
}
