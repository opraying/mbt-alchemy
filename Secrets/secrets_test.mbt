// Unit tests for opraying/alchemy/Secrets.

///|
test "Secrets ProcessEnv and DotEnv tags and layers" {
  let proc_entry = @Secrets.process_env(disabled=true)
  assert_eq(proc_entry.tag(), "alchemy/SecretProvider::ProcessEnv")
  let dotenv_entry = @Secrets.dot_env(
    paths=[".env", ".env.test"],
    expand_variables=true,
  )
  assert_eq(dotenv_entry.tag(), "alchemy/SecretProvider::DotEnv")
  let _ : @Effect.Layer[@Effect.NoEnv, @Effect.NoError, @Effect.NoEnv] = @Secrets.credentials_config()
  let _ : @Effect.Layer[@Effect.NoEnv, @Effect.NoError, @Effect.NoEnv] = @Secrets.stack_secrets_layer([
      dotenv_entry, proc_entry,
    ],
  )
}

///|
async test "log_loaded_keys emits debug log effect" {
  @Async.wait(@Secrets.log_loaded_keys("dotenv", ["API_KEY", "TOKEN"]))
  @Async.wait(@Secrets.log_loaded_keys("empty", []))
}
