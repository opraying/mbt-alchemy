// expect: error 4086 delete~ are required

///|
fn case_err() -> @Effect.Layer[@Effect.NoEnv, @Effect.NoError, @Effect.NoEnv] {
  let cls : @Alchemy.ResourceClass[Json] = @Alchemy.ResourceClass::make(
    "Inf.Bucket",
  )
  @Alchemy.ProviderTag::succeed_json(cls, reconcile=fn(inp) {
    @Effect.succeed(Json::string(inp.id()))
  })
}
