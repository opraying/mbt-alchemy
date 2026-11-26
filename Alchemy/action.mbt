/// - **Overlay**: Stack Action graph nodes over `alchemy/Action`.

///|
/// Callable handle for a registered Alchemy Action definition (`Action(type, run)`).
#external
pub type ActionClass[In, Out]

///|
#module("alchemy/Action")
extern "js" fn ffi_action_define(
  type_name : String,
  runner : @ffi.Js,
) -> @ffi.Js = "Action"

///|
#module("alchemy/Action")
extern "js" fn ffi_action_tagged_factory() -> @ffi.Js = "Action"

///|
extern "js" fn ffi_action_make_fn(handler : (@ffi.Js) -> @ffi.Js) -> @ffi.Js =
  #| (handler) => (input) => handler(input)

///|
/// Define an inline Alchemy `Action` whose body effect runs when inputs change or `--force` is used.
///
/// - **Upstream**: `alchemy/Action.Action`
pub fn[In, Out] ActionClass::create(
  type_name : String,
  run : (In) -> @Effect.Effect[Out, @Effect.NoError, @Effect.NoEnv],
) -> ActionClass[In, Out] {
  let js_runner = ffi_action_make_fn(fn(input) { @ffi.js(run(input.cast())) })
  ffi_action_define(type_name, js_runner).cast()
}

///|
/// Define an inline Alchemy `Action` that may fail with typed error `E`.
///
/// - **Upstream**: `alchemy/Action.Action`
pub fn[In, Out, E] ActionClass::create_fallible(
  type_name : String,
  run : (In) -> @Effect.Effect[Out, E, @Effect.NoEnv],
) -> ActionClass[In, Out] {
  let js_runner = ffi_action_make_fn(fn(input) { @ffi.js(run(input.cast())) })
  ffi_action_define(type_name, js_runner).cast()
}

///|
/// Define a tagged `Action` whose runner implementation is supplied later via `make_layer`.
///
/// - **Upstream**: `alchemy/Action.Action`
pub fn[In, Out] ActionClass::tagged(type_name : String) -> ActionClass[In, Out] {
  let factory = ffi_action_tagged_factory()
  @ffi.ffi_call1(factory, @ffi.js(type_name)).cast()
}

///|
/// Build a `Layer` providing the implementation runner for a tagged `ActionClass`.
///
/// - **Upstream**: `alchemy/Action.ActionClass.make`
pub fn[In, Out, E, RIn] ActionClass::make_layer(
  self : ActionClass[In, Out],
  run : (In) -> @Effect.Effect[Out, E, @Effect.NoEnv],
) -> @Effect.Layer[@Effect.NoEnv, E, RIn] {
  let js_runner = ffi_action_make_fn(fn(input) { @ffi.js(run(input.cast())) })
  @Effect.unsafe_layer_from_js(
    @ffi.ffi_method1(@ffi.js(self), "make", js_runner),
  )
}

///|
/// Register an action instance under `id` in the active `Stack`, returning `Output[Out, NoEnv]`.
///
/// - **Upstream**: `alchemy/Action.ActionClass`
pub fn[In, Out, R] ActionClass::call(
  self : ActionClass[In, Out],
  id : String,
  input : In,
) -> @Effect.Effect[Output[Out, @Effect.NoEnv], @Effect.NoError, R] {
  @Effect.unsafe_from_js(
    @ffi.ffi_call2(@ffi.js(self), @ffi.js(id), @ffi.js(input)),
  )
}

///|
/// Register a singleton action instance using its `Type` as `LogicalId`.
///
/// - **Upstream**: `alchemy/Action.ActionClass`
pub fn[In, Out, R] ActionClass::call_default(
  self : ActionClass[In, Out],
  input : In,
) -> @Effect.Effect[Output[Out, @Effect.NoEnv], @Effect.NoError, R] {
  @Effect.unsafe_from_js(@ffi.ffi_call1(@ffi.js(self), @ffi.js(input)))
}

///|
/// Return the action's registered `Type` identifier.
///
/// - **Upstream**: `alchemy/Action.ActionClass.Type`
pub fn[In, Out] ActionClass::type_name(self : ActionClass[In, Out]) -> String {
  @ffi.ffi_to_string(@ffi.ffi_get(@ffi.js(self), "Type"))
}
