/// - **Overlay**: Typed State service tag, StateStoreError, InMemoryState, and lazy LocalState layers over `alchemy/State`.

///|
/// Errors raised by Alchemy state stores (`get`, `set`, `delete`, format/lock errors).
#derive(Eq, @debug.Debug)
pub(all) suberror StateStoreError {
  StateStoreError(message~ : String, http_status~ : Int?)
}

///|
pub extend StateStoreError with Eq::{equal, not_equal}

///|
pub extend StateStoreError with @debug.Debug::{to_repr}

///|
pub impl Show for StateStoreError with fn output(self, logger) {
  logger.write_string(self.message())
}

///|
pub extend StateStoreError with Show::{to_string, output}

///|
/// Read the human-readable error message from a `StateStoreError`.
///
/// - **Upstream**: `alchemy/State/State.StateStoreError`
pub fn StateStoreError::message(self : StateStoreError) -> String {
  let StateStoreError(message~, ..) = self
  message
}

///|
/// Read the optional HTTP status code associated with a remote `StateStoreError`.
///
/// - **Upstream**: `alchemy/State/State.StateStoreError.http`
pub fn StateStoreError::http_status(self : StateStoreError) -> Int? {
  let StateStoreError(http_status~, ..) = self
  http_status
}

///|
/// Decode a raw JS error into `StateStoreError`.
///
/// - **Extension**: MoonBit raw error decoder in `opraying/alchemy/State`.
pub fn StateStoreError::from_raw(raw : @Effect.RawError) -> StateStoreError {
  let http_status = match raw.get("http") {
    Some(Object(map)) =>
      match map.get("status") {
        Some(Number(n, ..)) => Some(n.to_int())
        _ => None
      }
    _ => None
  }
  StateStoreError(message=raw.message(), http_status~)
}

///|
/// Ambient `State` tag holding `Effect<StateService>` under key `"alchemy/State"`.
#external
pub type State

///|
pub impl @Effect.ServiceTag for State with fn service_id() {
  "alchemy/State"
}

///|
pub extend State with @Effect.ServiceTag::{service_id}

///|
/// Capability proof that `State` is present in `R`.
pub(open) trait HasState {
  fn state_cap(Self) -> @Effect.Provided[State]
}

///|
pub impl HasState for @Effect.Provided[State] with fn state_cap(self) {
  self
}

///|
/// Resolved `StateService` handle obtained from the `State` context service.
#external
pub type StateService

///|
/// Resolve the active `StateService` from the `State` context binding.
/// Note that `alchemy/State` stores `Effect<StateService>`, so this runs the inner effect automatically.
///
/// - **Upstream**: `alchemy/State/State.State`
pub fn[R : HasState] state_service() -> @Effect.Effect[
  StateService,
  StateStoreError,
  R,
] {
  let outer : @Effect.Effect[State, StateStoreError, R] = @Effect.service(
    HasState::state_cap,
  )
  outer.flat_map(fn(inner_eff) {
    let eff : @Effect.Effect[StateService, StateStoreError, R] = @Effect.unsafe_from_js(
      @ffi.js(inner_eff),
    )
    eff.decode_error_raw(fn(raw) { StateStoreError::from_raw(raw) })
  })
}

///|
#module("alchemy/State/InMemoryState")
extern "js" fn ffi_in_memory_state() -> @ffi.Js = "inMemoryState"

///|
#module("alchemy/State/InMemoryState")
extern "js" fn ffi_in_memory_state_with(
  initial_state : @ffi.Js,
  initial_outputs : @ffi.Js,
) -> @ffi.Js = "inMemoryState"

///|
/// Build an ephemeral in-memory `State` layer (ideal for tests and Hermitian bundles).
///
/// - **Upstream**: `alchemy/State/InMemoryState.inMemoryState`
pub fn in_memory(
  initial_state? : Json,
  initial_outputs? : Json,
) -> @Effect.Layer[@Effect.Provided[State], StateStoreError, @Effect.NoEnv] {
  let layer = match (initial_state, initial_outputs) {
    (None, None) => ffi_in_memory_state()
    _ => {
      let s = match initial_state {
        Some(j) => @ffi.ffi_json_to_js(j)
        None => @ffi.ffi_obj_new()
      }
      let o = match initial_outputs {
        Some(j) => @ffi.ffi_json_to_js(j)
        None => @ffi.ffi_obj_new()
      }
      ffi_in_memory_state_with(s, o)
    }
  }
  @Effect.unsafe_layer_from_js(layer)
}

///|
extern "js" fn ffi_local_state_promise() -> () -> @ffi.Js =
  #| () => import("alchemy/State/LocalState").then((m) => m.localState())

///|
/// Build the filesystem-backed `.alchemy/state` `State` layer (Node/Bun).
/// Loaded lazily so neutral/Hermes bundles without `node:fs` prune it cleanly.
///
/// - **Upstream**: `alchemy/State/LocalState.localState`
pub fn local_state() -> @Effect.Layer[
  @Effect.Provided[State],
  StateStoreError,
  @Effect.NoEnv,
] {
  @Effect.Layer::unsafe_from_promise(ffi_local_state_promise())
}

///|
/// Return the state store driver slug (`"inmemory"`, `"local"`, `"http"`, ...).
///
/// - **Upstream**: `alchemy/State/State.StateService.id`
pub fn StateService::id(self : StateService) -> String {
  @ffi.ffi_to_string(@ffi.ffi_get(@ffi.js(self), "id"))
}

///|
fn[A, R] wrap_state_call(
  eff : @ffi.Js,
  decode : (@ffi.Js) -> A,
) -> @Effect.Effect[A, StateStoreError, R] {
  let raw : @Effect.Effect[@ffi.Js, StateStoreError, R] = @Effect.unsafe_from_js(
    eff,
  )
  raw
  .decode_error_raw(fn(r) { StateStoreError::from_raw(r) })
  .map(decode)
}

///|
/// Read the wire/format version reported by this state store.
///
/// - **Upstream**: `alchemy/State/State.StateService.getVersion`
pub fn[R] StateService::get_version(
  self : StateService,
) -> @Effect.Effect[Int, StateStoreError, R] {
  wrap_state_call(@ffi.ffi_method0(@ffi.js(self), "getVersion"), fn(v) {
    @ffi.ffi_to_int32(v).to_int()
  })
}

///|
/// List all stack names stored in this backend.
///
/// - **Upstream**: `alchemy/State/State.StateService.listStacks`
pub fn[R] StateService::list_stacks(
  self : StateService,
) -> @Effect.Effect[Array[String], StateStoreError, R] {
  wrap_state_call(@ffi.ffi_method0(@ffi.js(self), "listStacks"), fn(v) {
    let fixed : FixedArray[String] = v.cast()
    Array::from_fixed_array(fixed)
  })
}

///|
/// List all stage names present under `stack`.
///
/// - **Upstream**: `alchemy/State/State.StateService.listStages`
pub fn[R] StateService::list_stages(
  self : StateService,
  stack : String,
) -> @Effect.Effect[Array[String], StateStoreError, R] {
  wrap_state_call(
    @ffi.ffi_method1(@ffi.js(self), "listStages", @ffi.js(stack)),
    fn(v) {
      let fixed : FixedArray[String] = v.cast()
      Array::from_fixed_array(fixed)
    },
  )
}

///|
extern "js" fn ffi_state_req(
  stack : String,
  stage : String,
  fqn : String,
) -> @ffi.Js =
  #| (stack, stage, fqn) => ({ stack, stage, fqn })

///|
extern "js" fn ffi_state_set_req(
  stack : String,
  stage : String,
  fqn : String,
  value : @ffi.Js,
) -> @ffi.Js =
  #| (stack, stage, fqn, value) => ({ stack, stage, fqn, value })

///|
extern "js" fn ffi_state_stage_req(stack : String, stage : String) -> @ffi.Js =
  #| (stack, stage) => ({ stack, stage })

///|
extern "js" fn ffi_state_delete_stack_req(
  stack : String,
  stage : String?,
) -> @ffi.Js =
  #| (stack, stage) => stage === undefined ? { stack } : { stack, stage }

///|
/// Read a persisted resource/action state row by `(stack, stage, fqn)`.
///
/// - **Upstream**: `alchemy/State/State.StateService.get`
pub fn[R] StateService::get_json(
  self : StateService,
  stack : String,
  stage : String,
  fqn : String,
) -> @Effect.Effect[Json?, StateStoreError, R] {
  wrap_state_call(
    @ffi.ffi_method1(@ffi.js(self), "get", ffi_state_req(stack, stage, fqn)),
    fn(v) {
      if @ffi.ffi_is_nullish(v) {
        None
      } else {
        Some(@ffi.ffi_js_to_json(v))
      }
    },
  )
}

///|
/// Write a persisted resource/action state row under `(stack, stage, fqn)`.
///
/// - **Upstream**: `alchemy/State/State.StateService.set`
pub fn[R] StateService::set_json(
  self : StateService,
  stack : String,
  stage : String,
  fqn : String,
  value : Json,
) -> @Effect.Effect[Json, StateStoreError, R] {
  wrap_state_call(
    @ffi.ffi_method1(
      @ffi.js(self),
      "set",
      ffi_state_set_req(stack, stage, fqn, @ffi.ffi_json_to_js(value)),
    ),
    @ffi.ffi_js_to_json,
  )
}

///|
/// Delete a persisted state row at `(stack, stage, fqn)`.
///
/// - **Upstream**: `alchemy/State/State.StateService.delete`
pub fn[R] StateService::delete(
  self : StateService,
  stack : String,
  stage : String,
  fqn : String,
) -> @Effect.Effect[Unit, StateStoreError, R] {
  wrap_state_call(
    @ffi.ffi_method1(@ffi.js(self), "delete", ffi_state_req(stack, stage, fqn)),
    fn(_) { () },
  )
}

///|
/// Delete all persisted rows and outputs for `stack` (or a single `stage`).
///
/// - **Upstream**: `alchemy/State/State.StateService.deleteStack`
pub fn[R] StateService::delete_stack(
  self : StateService,
  stack : String,
  stage? : String,
) -> @Effect.Effect[Unit, StateStoreError, R] {
  wrap_state_call(
    @ffi.ffi_method1(
      @ffi.js(self),
      "deleteStack",
      ffi_state_delete_stack_req(stack, stage),
    ),
    fn(_) { () },
  )
}

///|
/// List all persisted FQNs for `(stack, stage)`.
///
/// - **Upstream**: `alchemy/State/State.StateService.list`
pub fn[R] StateService::list(
  self : StateService,
  stack : String,
  stage : String,
) -> @Effect.Effect[Array[String], StateStoreError, R] {
  wrap_state_call(
    @ffi.ffi_method1(@ffi.js(self), "list", ffi_state_stage_req(stack, stage)),
    fn(v) {
      let fixed : FixedArray[String] = v.cast()
      Array::from_fixed_array(fixed)
    },
  )
}

///|
/// Read the persisted stack output value for `(stack, stage)`.
///
/// - **Upstream**: `alchemy/State/State.StateService.getOutput`
pub fn[R] StateService::get_output(
  self : StateService,
  stack : String,
  stage : String,
) -> @Effect.Effect[Json?, StateStoreError, R] {
  wrap_state_call(
    @ffi.ffi_method1(
      @ffi.js(self),
      "getOutput",
      ffi_state_stage_req(stack, stage),
    ),
    fn(v) {
      if @ffi.ffi_is_nullish(v) {
        None
      } else {
        Some(@ffi.ffi_js_to_json(v))
      }
    },
  )
}

///|
/// Persist the stack output value for `(stack, stage)`.
///
/// - **Upstream**: `alchemy/State/State.StateService.setOutput`
pub fn[R] StateService::set_output(
  self : StateService,
  stack : String,
  stage : String,
  value : Json,
) -> @Effect.Effect[Json, StateStoreError, R] {
  wrap_state_call(
    @ffi.ffi_method1(
      @ffi.js(self),
      "setOutput",
      ffi_state_set_req(stack, stage, "", @ffi.ffi_json_to_js(value)),
    ),
    @ffi.ffi_js_to_json,
  )
}
