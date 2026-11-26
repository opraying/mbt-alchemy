/// - **Overlay**: Command execution, `Build`, `Exec`, and `Dev` resources and providers over `alchemy/Command`.

///|
/// Errors raised by Alchemy shell command resources (`Command.Build`, `Command.Exec`, `Command.Dev`).
#derive(Eq, @debug.Debug)
pub(all) suberror CommandError {
  UnexpectedExit(command~ : String, exit_code~ : Int32, stderr~ : String)
  CommandTimedOut(command~ : String, timeout~ : String)
  OutputNotFound(command~ : String, outdir~ : String)
  RawCommandError(command~ : String, message~ : String)
}

///|
pub extend CommandError with Eq::{equal, not_equal}

///|
pub extend CommandError with @debug.Debug::{to_repr}

///|
pub impl Show for CommandError with fn output(self, logger) {
  logger.write_string(self.message())
}

///|
pub extend CommandError with Show::{to_string, output}

///|
/// Return the formatted message describing this `CommandError`.
///
/// - **Upstream**: `alchemy/Command/Command.CommandError.message`
pub fn CommandError::message(self : CommandError) -> String {
  match self {
    UnexpectedExit(command~, exit_code~, stderr~) =>
      "Command \"" +
      command +
      "\" exited with code " +
      exit_code.to_string() +
      ": " +
      stderr
    CommandTimedOut(command~, timeout~) =>
      "Command \"" + command + "\" timed out after " + timeout
    OutputNotFound(command~, outdir~) =>
      "Command \"" + command + "\" missing outdir \"" + outdir + "\""
    RawCommandError(message~, ..) => message
  }
}

///|
fn raw_cmd_str(raw : @Effect.RawError, key : String) -> String {
  match raw.get(key) {
    Some(String(s)) => s
    Some(other) => other.stringify()
    None => ""
  }
}

///|
/// Decode a raw JS error into `CommandError`.
///
/// - **Extension**: MoonBit raw error decoder in `opraying/alchemy/Command`.
pub fn CommandError::from_raw(raw : @Effect.RawError) -> CommandError {
  let command = raw_cmd_str(raw, "command")
  let reason = @ffi.ffi_reason_value(@ffi.js(raw))
  if @ffi.ffi_is_nullish(reason) {
    return RawCommandError(command~, message=raw.message())
  }
  match raw.reason_tag() {
    Some("UnexpectedExit") =>
      UnexpectedExit(
        command~,
        exit_code=@ffi.ffi_to_int32(@ffi.ffi_get(reason, "exitCode")).to_int(),
        stderr=@ffi.ffi_to_string(@ffi.ffi_get(reason, "stderr")),
      )
    Some("CommandTimedOut") =>
      CommandTimedOut(
        command~,
        timeout=@ffi.ffi_to_string(@ffi.ffi_get(reason, "timeout")),
      )
    Some("OutputNotFound") =>
      OutputNotFound(
        command~,
        outdir=@ffi.ffi_to_string(@ffi.ffi_get(reason, "outdir")),
      )
    _ => RawCommandError(command~, message=raw.message())
  }
}

///|
/// Result of running a finite shell command (`exitCode`, `stdout`, `stderr`).
#derive(Eq, @debug.Debug)
pub(all) struct CommandOutput {
  exit_code : Int32
  stdout : String
  stderr : String
}

///|
pub extend CommandOutput with Eq::{equal, not_equal}

///|
pub extend CommandOutput with @debug.Debug::{to_repr}

///|
/// Base properties passed to `CommandExecutor::run` and `Command.*` resources.
#derive(Eq, @debug.Debug)
pub(all) struct CommandProps {
  command : String
  cwd : String?
  shell : Bool
  env : Map[String, String]
  timeout : String?
}

///|
pub extend CommandProps with Eq::{equal, not_equal}

///|
pub extend CommandProps with @debug.Debug::{to_repr}

///|
/// Construct `CommandProps` with sensible defaults.
///
/// - **Upstream**: `alchemy/Command/Command.CommandRunProps`
pub fn CommandProps::new(
  command : String,
  cwd? : String,
  shell~ : Bool = false,
  env~ : Map[String, String] = Map([]),
  timeout? : String,
) -> CommandProps {
  { command, cwd, shell, env, timeout, }
}

///|
/// Convert `CommandProps` into plain JS props object.
fn command_props_to_js(props : CommandProps) -> @ffi.Js {
  let obj = @ffi.ffi_obj_new()
  @ffi.ffi_obj_set(obj, "command", @ffi.js(props.command))
  match props.cwd {
    Some(c) => @ffi.ffi_obj_set(obj, "cwd", @ffi.js(c))
    None => ()
  }
  @ffi.ffi_obj_set(obj, "shell", @ffi.js(props.shell))
  if !props.env.is_empty() {
    @ffi.ffi_obj_set(
      obj,
      "env",
      @ffi.ffi_map_to_record(props.env, fn(v) { @ffi.js(v) }),
    )
  }
  match props.timeout {
    Some(t) => @ffi.ffi_obj_set(obj, "timeout", @ffi.js(t))
    None => ()
  }
  obj
}

///|
/// Ambient `CommandExecutor` service (`"alchemy/Command/CommandExecutor"`).
#external
pub type CommandExecutor

///|
pub impl @Effect.ServiceTag for CommandExecutor with fn service_id() {
  "alchemy/Command/CommandExecutor"
}

///|
pub extend CommandExecutor with @Effect.ServiceTag::{service_id}

///|
/// Capability proof that `CommandExecutor` is present in `R`.
pub(open) trait HasCommandExecutor {
  fn command_executor_cap(Self) -> @Effect.Provided[CommandExecutor]
}

///|
pub impl HasCommandExecutor for @Effect.Provided[CommandExecutor] with fn command_executor_cap(
  self,
) {
  self
}

///|
/// Read `CommandExecutor` from context.
///
/// - **Upstream**: `alchemy/Command/Command.CommandExecutor`
pub fn[E, R : HasCommandExecutor] executor() -> @Effect.Effect[
  CommandExecutor,
  E,
  R,
] {
  @Effect.service(HasCommandExecutor::command_executor_cap)
}

///|
/// Run a shell command with `CommandExecutor` and a progress `session`.
///
/// - **Upstream**: `alchemy/Command/Command.CommandExecutor.run`
pub fn[R] CommandExecutor::run(
  self : CommandExecutor,
  props : CommandProps,
  session~ : @Alchemy.ScopedPlanStatusSession = @Alchemy.ScopedPlanStatusSession::noop(),
) -> @Effect.Effect[CommandOutput, CommandError, R] {
  let raw : @Effect.Effect[@ffi.Js, CommandError, R] = @Effect.unsafe_from_js(
    @ffi.ffi_method2(
      @ffi.js(self),
      "run",
      command_props_to_js(props),
      @ffi.js(session),
    ),
  )
  raw
  .decode_error_raw(fn(r) { CommandError::from_raw(r) })
  .map(fn(res) {
    {
      exit_code: @ffi.ffi_to_int32(@ffi.ffi_get(res, "exitCode")).to_int(),
      stdout: @ffi.ffi_to_string(@ffi.ffi_get(res, "stdout")),
      stderr: @ffi.ffi_to_string(@ffi.ffi_get(res, "stderr")),
    }
  })
}

///|
#module("alchemy/Command")
extern "js" fn ffi_cmd_providers() -> @ffi.Js = "providers"

///|
#module("alchemy/Command")
extern "js" fn ffi_cmd_executor_live() -> @ffi.Js = "CommandExecutorLive"

///|
/// Return the `ResourceClass` for `Command.Build`.
///
/// - **Upstream**: `alchemy/Command.Build`
pub fn build_resource() -> @Alchemy.ResourceClass[Json] {
  @Alchemy.ResourceClass::make("Command.Build")
}

///|
/// Return the `ResourceClass` for `Command.Exec`.
///
/// - **Upstream**: `alchemy/Command.Exec`
pub fn exec_resource() -> @Alchemy.ResourceClass[Json] {
  @Alchemy.ResourceClass::make("Command.Exec")
}

///|
/// Return the `ResourceClass` for `Command.Dev`.
///
/// - **Upstream**: `alchemy/Command.Dev`
pub fn dev_resource() -> @Alchemy.ResourceClass[Json] {
  @Alchemy.ResourceClass::make("Command.Dev")
}

///|
/// Live `CommandExecutor` Effect `Layer` (`CommandExecutorLive()`).
///
/// - **Upstream**: `alchemy/Command.CommandExecutorLive`
pub fn executor_live() -> @Effect.Layer[
  @Effect.Provided[CommandExecutor],
  CommandError,
  @Effect.NoEnv,
] {
  @Effect.unsafe_layer_from_js(ffi_cmd_executor_live())
}

///|
/// Providers layer supplying `Command.Build`, `Command.Exec`, `Command.Dev`, and legacy aliases.
///
/// - **Upstream**: `alchemy/Command.providers`
pub fn providers() -> @Effect.Layer[@Effect.NoEnv, CommandError, @Effect.NoEnv] {
  @Effect.unsafe_layer_from_js(ffi_cmd_providers())
}

///|
/// Declare a `Command.Build` resource (`command`, `outdir`, optional `cwd`/`shell`/`env`/`timeout`/`memo`).
///
/// - **Upstream**: `alchemy/Command.Build`
pub fn[R] build(
  id : String,
  command~ : String,
  outdir~ : String,
  cwd? : String,
  shell~ : Bool = false,
  env~ : Map[String, String] = Map([]),
  memo~ : Bool = true,
) -> @Effect.Effect[@Alchemy.Resource[Json], @Effect.NoError, R] {
  let obj = command_props_to_js(CommandProps::new(command, cwd?, shell~, env~))
  @ffi.ffi_obj_set(obj, "outdir", @ffi.js(outdir))
  @ffi.ffi_obj_set(obj, "memo", @ffi.js(memo))
  build_resource().create(id, obj)
}

///|
/// Declare a `Command.Exec` resource (`command`, optional `cwd`/`shell`/`env`/`memo`).
///
/// - **Upstream**: `alchemy/Command.Exec`
pub fn[R] exec(
  id : String,
  command~ : String,
  cwd? : String,
  shell~ : Bool = false,
  env~ : Map[String, String] = Map([]),
  memo~ : Bool = true,
) -> @Effect.Effect[@Alchemy.Resource[Json], @Effect.NoError, R] {
  let obj = command_props_to_js(CommandProps::new(command, cwd?, shell~, env~))
  @ffi.ffi_obj_set(obj, "memo", @ffi.js(memo))
  exec_resource().create(id, obj)
}

///|
/// Declare a local `Command.Dev` long-running command resource.
///
/// - **Upstream**: `alchemy/Command.Dev`
pub fn[R] dev(
  id : String,
  command~ : String,
  cwd? : String,
  shell~ : Bool = false,
  env~ : Map[String, String] = Map([]),
  wait_for_url~ : Bool = false,
  port? : Int32,
) -> @Effect.Effect[@Alchemy.Resource[Json], @Effect.NoError, R] {
  let obj = command_props_to_js(CommandProps::new(command, cwd?, shell~, env~))
  @ffi.ffi_obj_set(obj, "waitForUrl", @ffi.js(wait_for_url))
  match port {
    Some(p) => @ffi.ffi_obj_set(obj, "port", @ffi.js(p))
    None => ()
  }
  dev_resource().create(id, obj)
}
