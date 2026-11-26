// expect: ok

///|
fn case_ok() -> @Effect.Effect[String, @Alchemy.AlchemyError, @Effect.NoEnv] {
  let lit : @Alchemy.Output[String, @Effect.NoEnv] = @Alchemy.Output::literal(
    "ok",
  )
  lit.evaluate_json(Json::object({}))
}
