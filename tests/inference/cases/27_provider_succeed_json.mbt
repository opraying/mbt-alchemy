// expect: ok
// A hand-written provider outputs `ProviderOf[Json]` and needs nothing from its environment.

///|
fn case_ok() -> @Effect.Layer[
  @Effect.Provided[@Alchemy.ProviderOf[Json]],
  @Effect.NoError,
  @Effect.NoEnv,
] {
  let cls : @Alchemy.ResourceClass[Json] = @Alchemy.ResourceClass::make(
    "Inf.Bucket",
  )
  @Alchemy.ProviderTag::succeed_json(
    cls,
    reconcile=fn(inp) { @Effect.succeed(Json::string(inp.id())) },
    delete=fn(_) { @Effect.succeed(()) },
  )
}
