// expect: ok

///|
fn case_ok() -> @Effect.Layer[@Effect.NoEnv, @Effect.NoError, @Effect.NoEnv] {
  @Secrets.stack_secrets_layer([@Secrets.process_env(), @Secrets.dot_env()])
}
