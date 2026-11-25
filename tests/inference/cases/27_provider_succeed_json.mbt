// expect: ok
fn case_ok() -> @Effect.Layer[@Effect.NoEnv, @Effect.NoError, @Effect.NoEnv] {
  let cls : @Alchemy.ResourceClass[Json] = @Alchemy.ResourceClass::make("Inf.Bucket")
  @Alchemy.ProviderTag::succeed_json(
    cls,
    reconcile=fn(inp) { @Effect.succeed(Json::string(inp.id())) },
    delete=fn(_) { @Effect.succeed(()) },
  )
}
