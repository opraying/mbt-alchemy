/// - **Overlay**: Additional state store drivers, sync/export, tree helpers, and state predicates over `alchemy/State/*`.

///|
/// A single resource entry returned by `export_state`.
///
/// - **Upstream**: `alchemy/State/Export.ExportedResource`
#derive(Eq, Debug)
pub(all) struct ExportedResource {
  stack : String
  stage : String
  fqn : String
  state : Json
}

///|
/// A single state tree entry returned by `read_state`.
///
/// - **Upstream**: `alchemy/State/Tree.StateEntry`
#derive(Eq, Debug)
pub(all) struct StateEntry {
  path : String
  kind : String
  value : Json
}

///|
fn[A, R] wrap_state_store(
  raw : @Effect.Effect[A, @Effect.RawError, R],
) -> @Effect.Effect[A, StateStoreError, R] {
  raw.map_error(StateStoreError::from_raw)
}

///|
/// Construct a mutable in-memory `StateService` instance directly (useful with `sync_state`).
///
/// - **Upstream**: `alchemy/State/InMemoryState.InMemoryService`
pub fn[R] in_memory_service(
  initial_state? : Json,
  initial_outputs? : Json,
) -> @Effect.Effect[StateService, StateStoreError, R] {
  let state_js = match initial_state {
    Some(v) => @ffi.ffi_json_to_js(v)
    None => @ffi.ffi_undefined()
  }
  let out_js = match initial_outputs {
    Some(v) => @ffi.ffi_json_to_js(v)
    None => @ffi.ffi_undefined()
  }
  wrap_state_store(
    @Effect.unsafe_from_js(ffi_in_memory_service(state_js, out_js)),
  )
}

///|
/// Build a filesystem-backed local `StateService` rooted at `.alchemy/state`.
///
/// - **Upstream**: `alchemy/State/LocalState.makeLocalState`
pub fn[R] local_state_service() -> @Effect.Effect[
  StateService,
  StateStoreError,
  R,
] {
  wrap_state_store(
    @Effect.unsafe_from_js(@ffi.ffi_lazy_effect(ffi_load_local_state)),
  )
}

///|
/// Copy all resource states and stack outputs from `source` into `destination`,
/// optionally restricting to the given `stacks`.
///
/// - **Upstream**: `alchemy/State/Sync.syncState`
pub fn[R] sync_state(
  source : StateService,
  destination : StateService,
  stacks~ : ArrayView[String] = [],
) -> @Effect.Effect[Unit, StateStoreError, R] {
  let opts = if stacks.length() == 0 {
    @ffi.ffi_undefined()
  } else {
    ffi_sync_opts(
      @ffi.ffi_array_from_fixed(
        FixedArray::from_iter(stacks.iter().map(@ffi.js)),
      ),
    )
  }
  wrap_state_store(
    @Effect.unsafe_from_js(
      ffi_sync_state(@ffi.js(source), @ffi.js(destination), opts),
    ),
  )
}

///|
/// Export resource state entries from the ambient `State` service, optionally filtered by `stack` and `stage`.
///
/// - **Upstream**: `alchemy/State/Export.exportState`
pub fn[R : HasState] export_state(
  stack? : String,
  stage? : String,
) -> @Effect.Effect[Array[ExportedResource], StateStoreError, R] {
  let _ : (R) -> @Effect.Provided[State] = HasState::state_cap
  let stack_js = match stack {
    Some(s) => @ffi.js(s)
    None => @ffi.ffi_undefined()
  }
  let stage_js = match stage {
    Some(s) => @ffi.js(s)
    None => @ffi.ffi_undefined()
  }
  let raw : @Effect.Effect[@ffi.Js, @Effect.RawError, R] = @Effect.unsafe_from_js(
    ffi_export_state(ffi_stack_stage_opts(stack_js, stage_js)),
  )
  wrap_state_store(raw).map(fn(doc : @ffi.Js) {
    let items : FixedArray[@ffi.Js] = @ffi.ffi_to_fixed_array(
      @ffi.ffi_get(doc, "resources"),
    )
    Array::from_fixed_array(items).map(fn(item) {
      {
        stack: @ffi.ffi_get(item, "stack").cast(),
        stage: @ffi.ffi_get(item, "stage").cast(),
        fqn: @ffi.ffi_get(item, "fqn").cast(),
        state: @ffi.ffi_js_to_json(@ffi.ffi_get(item, "state")),
      }
    })
  })
}

///|
/// List all `(stack, stage)` pairs present in the ambient `State` service.
///
/// - **Upstream**: `alchemy/State/Tree.allStages`
pub fn[R : HasState] all_stages(
  stack? : String,
  stage? : String,
) -> @Effect.Effect[Array[(String, String)], StateStoreError, R] {
  let _ : (R) -> @Effect.Provided[State] = HasState::state_cap
  let stack_js = match stack {
    Some(s) => @ffi.js(s)
    None => @ffi.ffi_undefined()
  }
  let stage_js = match stage {
    Some(s) => @ffi.js(s)
    None => @ffi.ffi_undefined()
  }
  let raw : @Effect.Effect[@ffi.Js, @Effect.RawError, R] = @Effect.unsafe_from_js(
    ffi_all_stages(ffi_stack_stage_opts(stack_js, stage_js)),
  )
  wrap_state_store(raw).map(fn(arr : @ffi.Js) {
    let items : FixedArray[@ffi.Js] = @ffi.ffi_to_fixed_array(arr)
    Array::from_fixed_array(items).map(fn(item) {
      let s : String = @ffi.ffi_get(item, "stack").cast()
      let st : String = @ffi.ffi_get(item, "stage").cast()
      (s, st)
    })
  })
}

///|
/// List state tree paths matching `path` in the ambient `State` service.
///
/// - **Upstream**: `alchemy/State/Tree.listState`
pub fn[R : HasState] list_state(
  path? : String,
  recursive~ : Bool = false,
) -> @Effect.Effect[Array[String], StateStoreError, R] {
  let _ : (R) -> @Effect.Provided[State] = HasState::state_cap
  let path_js = match path {
    Some(p) => @ffi.js(p)
    None => @ffi.ffi_undefined()
  }
  let raw : @Effect.Effect[@ffi.Js, @Effect.RawError, R] = @Effect.unsafe_from_js(
    ffi_list_state(ffi_tree_opts(path_js, recursive)),
  )
  wrap_state_store(raw).map(fn(arr : @ffi.Js) {
    Array::from_fixed_array(@ffi.ffi_to_fixed_array(arr)).map(fn(x) {
      (x.cast() : String)
    })
  })
}

///|
/// Read state entries at `path` from the ambient `State` service.
///
/// - **Upstream**: `alchemy/State/Tree.readState`
pub fn[R : HasState] read_state(
  path? : String,
  recursive~ : Bool = false,
) -> @Effect.Effect[Array[StateEntry], StateStoreError, R] {
  let _ : (R) -> @Effect.Provided[State] = HasState::state_cap
  let path_js = match path {
    Some(p) => @ffi.js(p)
    None => @ffi.ffi_undefined()
  }
  let raw : @Effect.Effect[@ffi.Js, @Effect.RawError, R] = @Effect.unsafe_from_js(
    ffi_read_state(ffi_tree_opts(path_js, recursive)),
  )
  wrap_state_store(raw).map(fn(arr : @ffi.Js) {
    let items : FixedArray[@ffi.Js] = @ffi.ffi_to_fixed_array(arr)
    Array::from_fixed_array(items).map(fn(item) {
      {
        path: @ffi.ffi_get(item, "path").cast(),
        kind: @ffi.ffi_get(item, "kind").cast(),
        value: @ffi.ffi_js_to_json(@ffi.ffi_get(item, "value")),
      }
    })
  })
}

///|
/// Delete state entries at `path` from the ambient `State` service, returning the deleted paths.
///
/// - **Upstream**: `alchemy/State/Tree.deleteState`
pub fn[R : HasState] delete_state(
  path : String,
  recursive~ : Bool = false,
) -> @Effect.Effect[Array[String], StateStoreError, R] {
  let _ : (R) -> @Effect.Provided[State] = HasState::state_cap
  let raw : @Effect.Effect[@ffi.Js, @Effect.RawError, R] = @Effect.unsafe_from_js(
    ffi_delete_state(ffi_tree_opts(@ffi.js(path), recursive)),
  )
  wrap_state_store(raw).map(fn(res : @ffi.Js) {
    Array::from_fixed_array(
      @ffi.ffi_to_fixed_array(@ffi.ffi_get(res, "deleted")),
    ).map(fn(x) { (x.cast() : String) })
  })
}

///|
/// List resources with `status == "replaced"` in `(stack, stage)`.
///
/// - **Upstream**: `alchemy/State/State.StateService.getReplacedResources`
pub fn[R] StateService::get_replaced_resources(
  self : StateService,
  stack : String,
  stage : String,
) -> @Effect.Effect[Array[Json], StateStoreError, R] {
  let raw : @Effect.Effect[@ffi.Js, @Effect.RawError, R] = @Effect.unsafe_from_js(
    @ffi.ffi_method1(
      @ffi.js(self),
      "getReplacedResources",
      ffi_stack_stage_opts(@ffi.js(stack), @ffi.js(stage)),
    ),
  )
  wrap_state_store(raw).map(fn(arr : @ffi.Js) {
    let items : FixedArray[@ffi.Js] = @ffi.ffi_to_fixed_array(arr)
    Array::from_fixed_array(items).map(@ffi.ffi_js_to_json)
  })
}

///|
/// Return `true` if a decoded state JSON object represents an action row (`kind === "action"`).
///
/// - **Upstream**: `alchemy/State/State.isActionState`
pub fn is_action_state(state : Json) -> Bool {
  ffi_is_action_state(@ffi.ffi_json_to_js(state))
}

///|
/// Return `true` if a decoded state JSON object represents a resource row (`kind !== "task"`).
///
/// - **Upstream**: `alchemy/State/State.isResourceState`
pub fn is_resource_state(state : Json) -> Bool {
  ffi_is_resource_state(@ffi.ffi_json_to_js(state))
}
