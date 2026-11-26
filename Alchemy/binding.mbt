/// - **Overlay**: Typed runtime/deploy capability bindings over `alchemy/Binding`.

///|
/// Handle representing a named `Binding.Service` capability (`id`).
#external
pub type BindingService[Shape]

///|
#module("alchemy/Binding")
extern "js" fn ffi_binding_service(id : String) -> @ffi.Js = "Service"

///|
extern "js" fn ffi_binding_host() -> @ffi.Js =
  #| () => import("alchemy/Binding").then((m) => m.Host)

///|
/// Create or reference a named `Binding.Service` tag (`alchemy/Binding.Service(id)`).
///
/// - **Upstream**: `alchemy/Binding.Service`
pub fn[Shape] BindingService::make(id : String) -> BindingService[Shape] {
  let factory = ffi_binding_service(id)
  if @ffi.ffi_typeof(factory) == "function" &&
    @ffi.ffi_typeof(@ffi.ffi_get(factory, "Service")) == "undefined" {
    // Handle curried `Binding.Service()(id)` vs direct `Binding.Service(id)`.
    @ffi.js(factory).cast()
  } else {
    factory.cast()
  }
}

///|
/// Invoke a binding constructor with a resource and JSON data payload.
///
/// - **Upstream**: `alchemy/Binding.Service`
pub fn[Shape, Out, E, R] BindingService::bind_json(
  self : BindingService[Shape],
  resource : Resource[Out],
  data? : Json,
) -> @Effect.Effect[Json, E, R] {
  let eff = match data {
    Some(d) =>
      @ffi.ffi_call2(@ffi.js(self), @ffi.js(resource), @ffi.ffi_json_to_js(d))
    None => @ffi.ffi_call1(@ffi.js(self), @ffi.js(resource))
  }
  @Effect.unsafe_from_js(eff).map(fn(v : Json) {
    @ffi.ffi_js_to_json(@ffi.js(v))
  })
}

///|
/// Read the enclosing host resource (`ResourceLike?`) from context inside a binding layer (`Binding.Host`).
///
/// - **Upstream**: `alchemy/Binding.Host`
pub fn[R] binding_host() -> @Effect.Effect[Resource[Json]?, @Effect.NoError, R] {
  @Effect.unsafe_from_js(@ffi.ffi_lazy_effect(ffi_binding_host)).map(fn(
    v : Json,
  ) {
    let raw = @ffi.js(v)
    if @ffi.ffi_is_nullish(raw) {
      None
    } else {
      Some(raw.cast())
    }
  })
}
