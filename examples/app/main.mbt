///|
fn main {
  let kv_cls : @Alchemy.ResourceClass[Json] = @Alchemy.ResourceClass::make(
    "Core.KV",
  )
  let provider = @Alchemy.ProviderTag::succeed_json(
    kv_cls,
    reconcile=fn(input) {
      @Effect.succeed(
        Json::object({
          "endpoint": Json::string("https://kv.internal/" + input.id()),
        }),
      )
    },
    delete=fn(_) { @Effect.succeed(()) },
  )

  let stack_prog : @Effect.Effect[
    @Alchemy.Output[String, @Effect.NoEnv],
    @Effect.NoError,
    @Alchemy.StackEnv[@Effect.Provided[@Alchemy.ProviderOf[Json]]],
  ] = @Alchemy.namespace_push(
    "edge",
    @Alchemy.retain(
      @Alchemy.renamed_id(
        kv_cls.create_json(
          "sessions",
          Json::object({ "ttl": Json::number(3600.0) }),
        ),
        "old-sessions",
      ),
    ).map(fn(res) {
      let url_out : @Alchemy.Output[String, @Effect.NoEnv] = @Alchemy.Output::of(
        res,
      ).prop("endpoint")
      url_out.map(fn(u) { u + "/v1" })
    }),
  )

  let stack = @Alchemy.ConfiguredStack::create(
    "pure-core-app",
    providers=provider,
    state=@State.in_memory(),
    stack_prog,
  )

  let state_prog : @Effect.Effect[
    (String, Int32, String?, String),
    @State.StateStoreError,
    @Effect.Provided[@State.State],
  ] = @Effect.gen(g => {
    let svc = @State.state_service().bind(g)
    let driver = svc.id()
    let ver = svc.get_version().bind(g)
    let _ = svc
      .set_output(
        stack.stack_name(),
        "prod",
        Json::object({ "status": Json::string("ready") }),
      )
      .bind(g)
    let saved = svc.get_output("pure-core-app", "prod").bind(g)
    let status = match saved {
      Some(Object(m)) =>
        match m.get("status") {
          Some(String(s)) => s
          _ => "missing"
        }
      _ => "missing"
    }
    let ref_base : @Alchemy.Output[Json, @Effect.NoEnv] = @Alchemy.Output::ref_(
      "edge/sessions",
    )
    let ref_out : @Alchemy.Output[String, @Effect.NoEnv] = ref_base.prop(
      "endpoint",
    )
    let _ = ref_out
    let lit_out : @Alchemy.Output[String, @Effect.NoEnv] = @Alchemy.Output::literal(
      "edge/sessions",
    )
    let evaluated : String = lit_out
      .map(fn(fqn) { fqn + ":ready" })
      .evaluate_json(Json::object({}))
      .map_error(fn(e) {
        @State.StateStoreError::StateStoreError(
          message=e.message(),
          http_status=None,
        )
      })
      .bind(g)
    (driver, ver, Some(status), evaluated)
  })

  let exec : @Effect.Effect[Unit, @State.StateStoreError, @Effect.NoEnv] = state_prog
    .provide_layer(@State.in_memory())
    .map(fn(res) {
      let (driver, _ver, status, evaluated) = res
      let st = status.unwrap_or("none")
      println(
        "app: stack=\{stack.stack_name()} state=\{driver} status=\{st} eval=\{evaluated}",
      )
    })

  let done : @Effect.Effect[Unit, @Effect.NoError, @Effect.NoEnv] = exec
    .exit()
    .map(fn(exit) {
      match exit {
        Success(_) => ()
        Failure(Fail(e)) => abort("app error: " + e.to_string())
        Failure(_) => abort("app defect")
      }
    })
  ignore(done.run_fork())
}
