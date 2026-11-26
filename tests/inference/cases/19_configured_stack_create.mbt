// expect: ok

///|
fn case_ok() -> @Alchemy.ConfiguredStack[String] {
  let cls : @Alchemy.ResourceClass[Json] = @Alchemy.ResourceClass::make(
    "Inf.Box",
  )
  let p = @Alchemy.ProviderTag::succeed_json(
    cls,
    reconcile=fn(inp) { @Effect.succeed(Json::string(inp.id())) },
    delete=fn(_) { @Effect.succeed(()) },
  )
  @Alchemy.ConfiguredStack::create(
    "inf-stack",
    providers=p,
    state=@State.in_memory(),
    cls.create_json("b1", Json::object({})).map(fn(r) { r.fqn() }),
  )
}
