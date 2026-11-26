// expect: error 4014 Mismatch

///|
fn case_err() -> @Alchemy.ConfiguredStack[String] {
  let cls : @Alchemy.ResourceClass[Json] = @Alchemy.ResourceClass::make(
    "Inf.Box",
  )
  let p = @Alchemy.ProviderTag::succeed_json(
    cls,
    reconcile=fn(inp) { @Effect.succeed(Json::string(inp.id())) },
    delete=fn(_) { @Effect.succeed(()) },
  )
  let bad_prog : @Effect.Effect[String, E1, @Effect.NoEnv] = @Effect.fail(A1)
  @Alchemy.ConfiguredStack::create(
    "inf-stack",
    providers=p,
    state=@State.in_memory(),
    bad_prog.map_error(fn(_) { () }),
  )
}
