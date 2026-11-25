///|
/// @service id="app/DeployHooks"
pub(all) struct DeployHooks {
  prefix : String
  format_fqn : (String) -> @Effect.Effect[String, @Effect.NoError, @Effect.NoEnv]
}

///|
/// @env
pub(all) struct StackAppEnv {
  hooks : @Effect.Provided[DeployHooks]
  stack : @Effect.Provided[@Alchemy.StackSpec]
  state : @Effect.Provided[@State.State]
}
