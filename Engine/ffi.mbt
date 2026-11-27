/// - **Overlay**: JS FFI declarations for Engine phase and apply-and-render bindings.

///|
#module("alchemy/Deploy")
extern "js" fn ffi_apply_and_render(plan : @ffi.Js) -> @ffi.Js = "applyAndRender"

///|
extern "js" fn ffi_alchemy_phase() -> @ffi.Js =
  #| () => import("alchemy/Phase").then((m) => m.ALCHEMY_PHASE)

///|
extern "js" fn ffi_is_alchemy_dev() -> @ffi.Js =
  #| () => import("alchemy/Phase").then((m) => typeof m.ALCHEMY_DEV.asEffect === "function" ? m.ALCHEMY_DEV.asEffect() : m.ALCHEMY_DEV)
