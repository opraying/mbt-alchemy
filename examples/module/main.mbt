///|
/// Build an Effect that plans and deploys a named resource bucket under the given stage.
#export_name("deploy_plan")
pub fn deploy_plan(
  name : String,
  stage : String,
) -> @Effect.Effect[String, @Engine.EngineError, @Effect.NoEnv] {
  let cls : @Alchemy.ResourceClass[Json] = @Alchemy.ResourceClass::make(
    "Module.Bucket",
  )
  let provider = @Alchemy.ProviderTag::succeed_json(
    cls,
    reconcile=fn(input) {
      @Effect.succeed(Json::object({ "id": Json::string(input.id()) }))
    },
    delete=fn(_) { @Effect.succeed(()) },
  )
  let prog : @Effect.Effect[
    String,
    @Effect.NoError,
    @Alchemy.StackEnv[@Effect.Provided[@Alchemy.ProviderOf[Json]]],
  ] = cls
    .create_json(name, Json::object({ "managedBy": Json::string("mbt") }))
    .map(fn(r) { r.fqn() })
  let stack = @Alchemy.ConfiguredStack::create(
    "ts-module-stack",
    providers=provider,
    state=@State.in_memory(),
    prog,
  )
  let quiet_eff = @Engine.deploy(stack, stage~)
  @Effect.MinimumLogLevel::provide(
    quiet_eff,
    @Effect.MinimumLogLevel(@Effect.LogLevel::None_),
  )
}

///|
/// Inspect the stack summary count for a resource prefix.
#export_name("describe_stack")
pub fn describe_stack(prefix : String, count : Int32) -> String {
  "\{prefix}:\{count}"
}
