/// - **Overlay**: Stack context, definition, and service wiring over `alchemy/Stack`.

///|
/// Ambient `Stack` specification recorded during stack program evaluation (`"Stack"`).
#external
pub type StackSpec

///|
pub impl @Effect.ServiceTag for StackSpec with fn service_id() {
  "Stack"
}

///|
pub extend StackSpec with @Effect.ServiceTag::{service_id}

///|
/// Capability proof that `StackSpec` is present in `R`.
pub(open) trait HasStack {
  fn stack_cap(Self) -> @Effect.Provided[StackSpec]
}

///|
pub impl HasStack for @Effect.Provided[StackSpec] with fn stack_cap(self) {
  self
}

///|
/// Return the `name` of this stack.
///
/// - **Upstream**: `alchemy/Stack.StackSpec.name`
pub fn StackSpec::name(self : StackSpec) -> String {
  @ffi.ffi_to_string(@ffi.ffi_get(@ffi.js(self), "name"))
}

///|
/// Return the `stage` of this stack.
///
/// - **Upstream**: `alchemy/Stack.StackSpec.stage`
pub fn StackSpec::stage(self : StackSpec) -> String {
  @ffi.ffi_to_string(@ffi.ffi_get(@ffi.js(self), "stage"))
}

///|
/// Return the declared resource FQNs on this `StackSpec`.
///
/// - **Upstream**: `alchemy/Stack.StackSpec.resources`
pub fn StackSpec::resource_fqns(self : StackSpec) -> Array[String] {
  let rec = @ffi.ffi_get(@ffi.js(self), "resources")
  Array::from_fixed_array(@ffi.ffi_record_keys(rec))
}

///|
/// Return the declared action FQNs on this `StackSpec`.
///
/// - **Upstream**: `alchemy/Stack.StackSpec.actions`
pub fn StackSpec::action_fqns(self : StackSpec) -> Array[String] {
  let rec = @ffi.ffi_get(@ffi.js(self), "actions")
  Array::from_fixed_array(@ffi.ffi_record_keys(rec))
}

///|
/// Return the evaluated stack output encoded as JSON.
///
/// - **Upstream**: `alchemy/Stack.StackSpec.output`
pub fn StackSpec::output_json(self : StackSpec) -> Json {
  @ffi.ffi_js_to_json(@ffi.ffi_get(@ffi.js(self), "output"))
}

///|
/// Read the ambient `StackSpec` from Effect Context.
///
/// - **Upstream**: `alchemy/Stack.Stack`
pub fn[E, R : HasStack] stack() -> @Effect.Effect[StackSpec, E, R] {
  @Effect.service(HasStack::stack_cap)
}

///|
extern "js" fn ffi_current_stack() -> @ffi.Js =
  #| () => import("alchemy/Stack").then((m) => m.CurrentStack)

///|
#module("alchemy/Stack")
extern "js" fn ffi_stack_ctor(
  name : String,
  options : @ffi.Js,
  eff : @ffi.Js,
) -> @ffi.Js = "Stack"

///|
/// Effect reading the current stack's `name` from context.
///
/// - **Upstream**: `alchemy/Stack.StackName`
pub fn[R : HasStack] stack_name() -> @Effect.Effect[String, @Effect.NoError, R] {
  @Effect.service(HasStack::stack_cap).map(fn(s) { s.name() })
}

///|
/// Optional effect reading the current `StackSpec` if running inside a stack.
///
/// - **Upstream**: `alchemy/Stack.CurrentStack`
pub fn[R] current_stack() -> @Effect.Effect[StackSpec?, @Effect.NoError, R] {
  @Effect.unsafe_from_js(@ffi.ffi_lazy_effect(ffi_current_stack)).map(fn(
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

///|
/// Configured stack effect produced by `Stack::define(...)`, ready to pass to `deploy` or `destroy`.
#external
pub type ConfiguredStack[A]

///|
extern "js" fn ffi_stack_options(
  providers : @ffi.Js,
  state : @ffi.Js,
  secrets : @ffi.Js,
) -> @ffi.Js =
  #| (providers, state, secrets) => secrets === undefined ? { providers, state } : { providers, state, secrets }

///|
/// Define an Alchemy stack binding `providers`, `state`, optional `secrets`, and a stack program returning `A`.
///
/// Typed like upstream `StackProps`: the `providers` and `state` layers may only require
/// `StackServices` (a provider layer that needs `CloudflareEnvironment` etc. is rejected until
/// those are supplied, e.g. by `provide_deps` or by using the family bundle
/// `@Cloudflare.providers()`), and the program runs in `StackEnv[P]`, so every resource it
/// declares must be served by what `providers` outputs (`@Cloudflare.r2_bucket` needs
/// `@Cloudflare.HasProviders`).
///
/// ```mbt nocheck
/// let stack = @Alchemy.ConfiguredStack::create(
///   "app",
///   providers=@Cloudflare.providers(),
///   state=@State.in_memory(),
///   @Effect.gen(g => {
///     let assets = @Cloudflare.r2_bucket("assets").bind(g)
///     assets.fqn()
///   }),
/// )
/// ```
///
/// - **Upstream**: `alchemy/Stack.Stack`
pub fn[A, P, PE, S, SE, E] ConfiguredStack::create(
  name : String,
  providers~ : @Effect.Layer[P, PE, StackServices],
  state~ : @Effect.Layer[S, SE, StackServices],
  secrets_layer? : @Effect.Layer[@Effect.NoEnv, @Effect.NoError, @Effect.NoEnv],
  program : @Effect.Effect[A, E, StackEnv[P]],
) -> ConfiguredStack[A] {
  ConfiguredStack::create_with_env(
    name,
    providers~,
    state~,
    secrets_layer?,
    program,
  )
}

///|
/// Define an Alchemy stack without checking requirements: the layers and the program may use
/// any environment types. Prefer `ConfiguredStack::create`; this is the escape hatch for
/// layers built in TypeScript or with untracked requirements.
///
/// - **Upstream**: `alchemy/Stack.Stack`
pub fn[A, POut, PE, PIn, SOut, SE, SIn, E, R] ConfiguredStack::create_with_env(
  name : String,
  providers~ : @Effect.Layer[POut, PE, PIn],
  state~ : @Effect.Layer[SOut, SE, SIn],
  secrets_layer? : @Effect.Layer[@Effect.NoEnv, @Effect.NoError, @Effect.NoEnv],
  program : @Effect.Effect[A, E, R],
) -> ConfiguredStack[A] {
  let secrets_js = match secrets_layer {
    Some(l) => @ffi.js(l)
    None => @ffi.ffi_undefined()
  }
  let opts = ffi_stack_options(@ffi.js(providers), @ffi.js(state), secrets_js)
  ffi_stack_ctor(name, opts, @ffi.js(program)).cast()
}

///|
/// Alias for `ConfiguredStack::define`: return the configured stack name attached to the stack effect.
///
/// - **Upstream**: `alchemy/Stack.ConfiguredStack.stackName`
pub fn[A] ConfiguredStack::stack_name(self : ConfiguredStack[A]) -> String {
  @ffi.ffi_to_string(@ffi.ffi_get(@ffi.js(self), "stackName"))
}

///|
/// View a `ConfiguredStack[A]` as its underlying `Effect[StackSpec, AlchemyError, NoEnv]`.
///
/// - **Extension**: MoonBit Effect bridge helper in `opraying/alchemy/Alchemy`.
pub fn[A, R] ConfiguredStack::as_effect(
  self : ConfiguredStack[A],
) -> @Effect.Effect[StackSpec, AlchemyError, R] {
  let raw : @Effect.Effect[StackSpec, @Effect.RawError, R] = @Effect.unsafe_from_js(
    self,
  )
  decode_alchemy_error(raw)
}
