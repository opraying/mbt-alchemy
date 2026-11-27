/// - **Overlay**: JS FFI declarations for Alchemy state store drivers, sync/export, tree queries, and state predicates.

///|
#module("alchemy/State/InMemoryState")
extern "js" fn ffi_in_memory_service(
  initial_state : @ffi.Js,
  initial_outputs : @ffi.Js,
) -> @ffi.Js = "InMemoryService"

///|
extern "js" fn ffi_load_local_state() -> @ffi.Js =
  #| () => import("alchemy/State/LocalState").then((m) => m.makeLocalState())

///|
extern "js" fn ffi_sync_opts(stacks : @ffi.Js) -> @ffi.Js =
  #| (stacks) => stacks === undefined ? undefined : ({ stacks })

///|
#module("alchemy/State/Sync")
extern "js" fn ffi_sync_state(
  source : @ffi.Js,
  destination : @ffi.Js,
  opts : @ffi.Js,
) -> @ffi.Js = "syncState"

///|
extern "js" fn ffi_stack_stage_opts(
  stack : @ffi.Js,
  stage : @ffi.Js,
) -> @ffi.Js =
  #| (stack, stage) => {
  #|   const o = {};
  #|   if (stack !== undefined) o.stack = stack;
  #|   if (stage !== undefined) o.stage = stage;
  #|   return o;
  #| }

///|
#module("alchemy/State/Export")
extern "js" fn ffi_export_state(opts : @ffi.Js) -> @ffi.Js = "exportState"

///|
#module("alchemy/State/Tree")
extern "js" fn ffi_all_stages(opts : @ffi.Js) -> @ffi.Js = "allStages"

///|
extern "js" fn ffi_tree_opts(path : @ffi.Js, recursive : Bool) -> @ffi.Js =
  #| (path, recursive) => {
  #|   const o = { recursive };
  #|   if (path !== undefined) o.path = path;
  #|   return o;
  #| }

///|
#module("alchemy/State/Tree")
extern "js" fn ffi_list_state(opts : @ffi.Js) -> @ffi.Js = "listState"

///|
#module("alchemy/State/Tree")
extern "js" fn ffi_read_state(opts : @ffi.Js) -> @ffi.Js = "readState"

///|
#module("alchemy/State/Tree")
extern "js" fn ffi_delete_state(opts : @ffi.Js) -> @ffi.Js = "deleteState"

///|
#module("alchemy/State/State")
extern "js" fn ffi_is_action_state(state : @ffi.Js) -> Bool = "isActionState"

///|
#module("alchemy/State/State")
extern "js" fn ffi_is_resource_state(state : @ffi.Js) -> Bool = "isResourceState"
