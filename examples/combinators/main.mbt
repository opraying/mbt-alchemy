///|
fn main {
  let cls : @Alchemy.ResourceClass[Json] = @Alchemy.ResourceClass::make(
    "Combinator.Item",
  )
  let deleted : Array[String] = []
  // One provider and one state store serve two stacks and a drift check. They need nothing
  // from their environment, so they are typed `NoEnv` and relaxed (`Layer::relax`) where a
  // stack wants `StackServices`.
  let provider : @Effect.Layer[
    @Effect.Provided[@Alchemy.ProviderOf[Json]],
    @Effect.NoError,
    @Effect.NoEnv,
  ] = @Alchemy.ProviderTag::succeed_json(
    cls,
    reconcile=fn(input) {
      @Effect.succeed(Json::object({ "id": Json::string(input.id()) }))
    },
    delete=fn(input) {
      deleted.push(input.id())
      @Effect.succeed(())
    },
    read=fn(input) {
      @Effect.succeed(Some(Json::object({ "id": Json::string(input.id()) })))
    },
  )
  let seed : @Alchemy.ActionClass[Json, Json] = @Alchemy.ActionClass::create(
    "Combinator.Seed",
    fn(_p) { @Effect.succeed(Json::string("seeded")) },
  )
  let shared_state : @Effect.Layer[
    @Effect.Provided[@State.State],
    @State.StateStoreError,
    @Effect.NoEnv,
  ] = @State.in_memory()

  let prog_v1 : @Effect.Effect[
    String,
    @Effect.NoError,
    @Alchemy.StackEnv[@Effect.Provided[@Alchemy.ProviderOf[Json]]],
  ] = @Alchemy.namespace_push(
    "network",
    @Effect.gen(g => {
      let item_eff = cls.create_json(
        "legacy-db",
        Json::object({ "tier": Json::string("small") }),
      )
      let item = @Alchemy.retain(item_eff).bind(g)
      let _ = seed.call("seed", Json::object({})).bind(g)
      item.fqn()
    }),
  )
  let stack_v1 = @Alchemy.ConfiguredStack::create(
    "comb-stack",
    providers=provider.relax(),
    state=shared_state.relax(),
    prog_v1,
  )

  let prog_v2 : @Effect.Effect[
    String,
    @Effect.NoError,
    @Alchemy.StackEnv[@Effect.Provided[@Alchemy.ProviderOf[Json]]],
  ] = @Alchemy.namespace_push(
    "network",
    @Alchemy.destroy_policy(
      @Alchemy.renamed_id(
        cls.create_json(
          "primary-db",
          Json::object({ "tier": Json::string("large") }),
        ),
        "legacy-db",
      ),
    ).map(fn(r) { r.fqn() }),
  )
  let stack_v2 = @Alchemy.ConfiguredStack::create(
    "comb-stack",
    providers=provider.relax(),
    state=shared_state.relax(),
    prog_v2,
  )

  let p_err : @Effect.Layer[
    @Effect.Provided[@Alchemy.ProviderOf[Json]],
    @Engine.EngineError,
    @Effect.NoEnv,
  ] = provider.map_error(fn(_e : @Effect.NoError) {
    @Engine.EngineError::Config(message="")
  })
  let s_err : @Effect.Layer[
    @Effect.Provided[@State.State],
    @Engine.EngineError,
    @Effect.NoEnv,
  ] = shared_state.map_error(fn(e) {
    @Engine.EngineError::StateStore(message=e.message(), inner=e)
  })
  let drift_layer = @Effect.Layer::merge2(p_err, s_err, fn(_a, b) { b })

  let run_eff : @Effect.Effect[Unit, @Engine.EngineError, @Effect.NoEnv] = @Effect.gen(g => {
      let f1 = @Engine.deploy(stack_v1, stage="dev").bind(g)
      let f2 = @Engine.deploy(stack_v2, stage="dev").bind(g)
      let raw_drift : @Effect.Effect[
        Map[String, @Engine.DriftResourceResult],
        @Engine.EngineError,
        @Effect.Provided[@State.State],
      ] = @Engine.drift_detect("comb-stack", "dev")
      let drift_map : Map[String, @Engine.DriftResourceResult] = raw_drift
        .provide_layer(drift_layer)
        .bind(g)
      let status = drift_map
        .get("network/primary-db")
        .map(fn(d) { d.action })
        .unwrap_or("missing")
      @Engine.destroy(stack_v2, stage="dev").bind(g)
      println(
        "combinators: v1=\{f1} v2=\{f2} drift=\{status} deleted=\{deleted.length()}",
      )
    },
  )
  let quiet : @Effect.Effect[Unit, @Engine.EngineError, @Effect.NoEnv] = @Effect.MinimumLogLevel::provide(
    run_eff,
    @Effect.MinimumLogLevel(@Effect.LogLevel::None_),
  )
  let done : @Effect.Effect[Unit, @Effect.NoError, @Effect.NoEnv] = quiet
    .exit()
    .map(fn(exit) {
      match exit {
        Success(_) => ()
        Failure(Fail(e)) => abort("combinators error: " + e.to_string())
        Failure(_) => abort("combinators defect")
      }
    })
  ignore(done.run_fork())
}
