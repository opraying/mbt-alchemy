// Unit tests for opraying/alchemy/Command.

///|
test "CommandProps and resource descriptors match upstream types" {
  let props = @Command.CommandProps::new(
    "echo ok",
    cwd=".",
    shell=true,
    env=Map::from_array([("FOO", "bar")]),
    timeout="5 seconds",
  )
  assert_eq(props.command, "echo ok")
  assert_eq(props.shell, true)
  assert_eq(@Command.build_resource().type_name(), "Command.Build")
  assert_eq(@Command.exec_resource().type_name(), "Command.Exec")
  assert_eq(@Command.dev_resource().type_name(), "Command.Dev")
  let _ : @Effect.Layer[@Effect.NoEnv, @Command.CommandError, @Effect.NoEnv] = @Command.providers()
  let _ : @Effect.Layer[
    @Effect.Provided[@Command.CommandExecutor],
    @Command.CommandError,
    @Effect.NoEnv,
  ] = @Command.executor_live()
}

///|
test "extract_url parses dev server output URLs" {
  assert_eq(
    @Command.extract_url("Local: http://localhost:5173/ ready"),
    Some("http://localhost:5173/"),
  )
  assert_eq(@Command.extract_url("no url here"), None)
}
