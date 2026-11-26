// expect: ok

///|
fn case_ok() -> @Alchemy.ActionClass[Json, Json] {
  @Alchemy.ActionClass::create("Inf.Init", fn(inp) { @Effect.succeed(inp) })
}
