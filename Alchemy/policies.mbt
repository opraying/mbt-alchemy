/// - **Overlay**: Resource lifecycle decoration combinators (`RemovalPolicy`, `AdoptPolicy`, `RenamePolicy`, `ProviderMode`).

///|
/// Destruction behavior when a resource is removed or replaced.
#derive(Eq, @debug.Debug)
pub(all) enum RemovalMode {
  Retain
  Destroy
  Protect
}

///|
pub extend RemovalMode with Eq::{equal, not_equal}

///|
pub extend RemovalMode with @debug.Debug::{to_repr}

///|
pub impl Show for RemovalMode with fn output(self, logger) {
  logger.write_string(self.to_wire())
}

///|
pub extend RemovalMode with Show::{to_string, output}

///|
/// Wire string representation of `RemovalMode` (`"retain"`, `"destroy"`, or `"protect"`).
///
/// - **Upstream**: `alchemy/RemovalPolicy.RemovalPolicy`
pub fn RemovalMode::to_wire(self : RemovalMode) -> String {
  match self {
    Retain => "retain"
    Destroy => "destroy"
    Protect => "protect"
  }
}

///|
/// Context tag handle for `RemovalPolicy` (`"RemovalPolicy"`).
#external
pub type RemovalPolicy

///|
pub impl @Effect.ServiceTag for RemovalPolicy with fn service_id() {
  "RemovalPolicy"
}

///|
pub extend RemovalPolicy with @Effect.ServiceTag::{service_id}

///|
/// Construct a `RemovalPolicy` value for the Effect Context.
///
/// - **Upstream**: `alchemy/RemovalPolicy.RemovalPolicy`
pub fn RemovalPolicy::from_mode(mode : RemovalMode) -> RemovalPolicy {
  @ffi.js(mode.to_wire()).cast()
}

///|
/// Retain the physical resource when deleted or orphaned.
///
/// - **Upstream**: `alchemy/RemovalPolicy.retain`
pub fn[A, E, R] retain(
  effect : @Effect.Effect[A, E, R],
  enabled~ : Bool = true,
) -> @Effect.Effect[A, E, R] {
  let mode = if enabled { RemovalMode::Retain } else { RemovalMode::Destroy }
  @ffi.ffi_provide_service(
    @ffi.js(effect),
    @ffi.ffi_service_key_cached("RemovalPolicy"),
    @ffi.js(mode.to_wire()),
  ).cast()
}

///|
/// Destroy the physical resource when deleted or orphaned.
///
/// - **Upstream**: `alchemy/RemovalPolicy.destroy`
pub fn[A, E, R] destroy_policy(
  effect : @Effect.Effect[A, E, R],
  enabled~ : Bool = true,
) -> @Effect.Effect[A, E, R] {
  let mode = if enabled { RemovalMode::Destroy } else { RemovalMode::Retain }
  @ffi.ffi_provide_service(
    @ffi.js(effect),
    @ffi.ffi_service_key_cached("RemovalPolicy"),
    @ffi.js(mode.to_wire()),
  ).cast()
}

///|
/// Refuse deletion or replacement with `ProtectedResource`.
///
/// - **Upstream**: `alchemy/RemovalPolicy.protect`
pub fn[A, E, R] protect(
  effect : @Effect.Effect[A, E, R],
  enabled~ : Bool = true,
) -> @Effect.Effect[A, E, R] {
  let mode = if enabled { RemovalMode::Protect } else { RemovalMode::Destroy }
  @ffi.ffi_provide_service(
    @ffi.js(effect),
    @ffi.ffi_service_key_cached("RemovalPolicy"),
    @ffi.js(mode.to_wire()),
  ).cast()
}

///|
/// Context tag handle for `AdoptPolicy` (`"AdoptPolicy"`).
#external
pub type AdoptPolicy

///|
pub impl @Effect.ServiceTag for AdoptPolicy with fn service_id() {
  "AdoptPolicy"
}

///|
pub extend AdoptPolicy with @Effect.ServiceTag::{service_id}

///|
/// Control whether declarations inside `effect` may adopt pre-existing unowned cloud resources.
///
/// - **Upstream**: `alchemy/AdoptPolicy.adopt`
pub fn[A, E, R] adopt(
  effect : @Effect.Effect[A, E, R],
  enabled~ : Bool = true,
) -> @Effect.Effect[A, E, R] {
  @ffi.ffi_provide_service(
    @ffi.js(effect),
    @ffi.ffi_service_key_cached("AdoptPolicy"),
    @ffi.js(enabled),
  ).cast()
}

///|
#module("alchemy/AdoptPolicy")
extern "js" fn ffi_mark_unowned(attrs : @ffi.Js) -> @ffi.Js = "Unowned"

///|
#module("alchemy/AdoptPolicy")
extern "js" fn ffi_strip_unowned(attrs : @ffi.Js) -> @ffi.Js = "stripUnowned"

///|
extern "js" fn ffi_is_unowned(v : @ffi.Js) -> Bool =
  #| (v) => typeof v === "object" && v !== null && Object.getOwnPropertySymbols(v).some((s) => s.description === "alchemy/Unowned" && v[s] === true)

///|
/// Mark attributes returned from `read` as belonging to an external unowned resource.
///
/// - **Upstream**: `alchemy/AdoptPolicy.Unowned`
pub fn[T] mark_unowned(attrs : T) -> T {
  ffi_mark_unowned(@ffi.js(attrs)).cast()
}

///|
/// Strip the internal `Unowned` brand before persisting or exposing attributes.
///
/// - **Upstream**: `alchemy/AdoptPolicy.stripUnowned`
pub fn[T] strip_unowned(attrs : T) -> T {
  ffi_strip_unowned(@ffi.js(attrs)).cast()
}

///|
/// Return `true` when `attrs` was branded as `Unowned`.
///
/// - **Upstream**: `alchemy/AdoptPolicy.Unowned.is`
pub fn[T] is_unowned(attrs : T) -> Bool {
  ffi_is_unowned(@ffi.js(attrs))
}

///|
/// Former identifier of a renamed resource, either relative to its namespace or an absolute FQN.
#derive(Eq, @debug.Debug)
pub(all) enum FormerId {
  LogicalId(String)
  Fqn(String)
}

///|
pub extend FormerId with Eq::{equal, not_equal}

///|
pub extend FormerId with @debug.Debug::{to_repr}

///|
pub impl Show for FormerId with fn output(self, logger) {
  match self {
    LogicalId(id) => logger.write_string(id)
    Fqn(fqn) => logger.write_string(fqn)
  }
}

///|
pub extend FormerId with Show::{to_string, output}

///|
extern "js" fn ffi_rename_fqn_obj(fqn : String) -> @ffi.Js =
  #| (fqn) => ({ fqn })

///|
#module("alchemy/Rename")
extern "js" fn ffi_omit_rename_policy(eff : @ffi.Js) -> @ffi.Js = "omitRenamePolicy"

///|
/// Declare former logical ids or absolute FQNs so state migrates without recreating the resource.
///
/// - **Upstream**: `alchemy/Rename.renamedFrom`
pub fn[A, E, R] renamed_from(
  effect : @Effect.Effect[A, E, R],
  former_ids : ArrayView[FormerId],
) -> @Effect.Effect[A, E, R] {
  let encoded : FixedArray[@ffi.Js] = FixedArray::from_iter(
    former_ids
    .iter()
    .map(fn(item) {
      match item {
        LogicalId(id) => @ffi.js(id)
        Fqn(fqn) => ffi_rename_fqn_obj(fqn)
      }
    }),
  )
  @ffi.ffi_provide_service(
    @ffi.js(effect),
    @ffi.ffi_service_key_cached("RenamePolicy"),
    @ffi.js(encoded),
  ).cast()
}

///|
/// Convenience wrapper for renaming from a single relative logical id.
///
/// - **Extension**: MoonBit single-id convenience helper in `opraying/alchemy/Alchemy`.
pub fn[A, E, R] renamed_id(
  effect : @Effect.Effect[A, E, R],
  former_id : String,
) -> @Effect.Effect[A, E, R] {
  renamed_from(effect, [LogicalId(former_id)])
}

///|
/// Clear any inherited `RenamePolicy` for child resources declared inside `effect`.
///
/// - **Upstream**: `alchemy/Rename.omitRenamePolicy`
pub fn[A, E, R] omit_rename_policy(
  effect : @Effect.Effect[A, E, R],
) -> @Effect.Effect[A, E, R] {
  ffi_omit_rename_policy(@ffi.js(effect)).cast()
}

///|
/// Mode in which a resource's provider operates (`"live"` vs local emulation `"local"`).
#derive(Eq, @debug.Debug)
pub(all) enum ProviderMode {
  Live
  Local
}

///|
pub extend ProviderMode with Eq::{equal, not_equal}

///|
pub extend ProviderMode with @debug.Debug::{to_repr}

///|
pub impl Show for ProviderMode with fn output(self, logger) {
  logger.write_string(self.to_wire())
}

///|
pub extend ProviderMode with Show::{to_string, output}

///|
/// Convert `ProviderMode` to its wire string (`"live"` or `"local"`).
///
/// - **Upstream**: `alchemy/ProviderMode.ProviderMode`
pub fn ProviderMode::to_wire(self : ProviderMode) -> String {
  match self {
    Live => "live"
    Local => "local"
  }
}

///|
/// Prefix stamped on locally-emulated physical resource identities (`"dev:"`).
///
/// - **Upstream**: `alchemy/ProviderMode.LOCAL_ID_PREFIX`
pub let local_id_prefix : String = "dev:"

///|
/// `Context.Reference` holding `boolean | undefined` under key `"ProviderModePolicy"`.
#external
pub type ProviderModePreference

///|
pub impl @Effect.UpstreamReference for ProviderModePreference with fn reference_id() {
  "ProviderModePolicy"
}

///|
pub extend ProviderModePreference with @Effect.UpstreamReference::{reference_id}

///|
/// Opt resources inside `effect` out of local emulation when `enabled` is `true`.
///
/// - **Upstream**: `alchemy/ProviderMode.remote`
pub fn[A, E, R] remote(
  effect : @Effect.Effect[A, E, R],
  enabled~ : Bool = true,
) -> @Effect.Effect[A, E, R] {
  let pref : ProviderModePreference = @ffi.js(enabled).cast()
  effect.provide_upstream_reference(pref)
}

///|
#module("alchemy/ProviderMode")
extern "js" fn ffi_has_local_identity(v : @ffi.Js) -> Bool = "hasLocalIdentity"

///|
extern "js" fn ffi_default_provider_mode() -> @ffi.Js =
  #| () => import("alchemy/ProviderMode").then((m) => m.defaultProviderMode)

///|
/// Return `true` if `value` carries any `"dev:"`-prefixed local identity marker.
///
/// - **Upstream**: `alchemy/ProviderMode.hasLocalIdentity`
pub fn[T] has_local_identity(value : T) -> Bool {
  ffi_has_local_identity(@ffi.js(value))
}

///|
/// Resolve the default `ProviderMode` (`Local` in `alchemy dev`, else `Live`).
///
/// - **Upstream**: `alchemy/ProviderMode.defaultProviderMode`
pub fn[R] default_provider_mode() -> @Effect.Effect[
  ProviderMode,
  @Effect.NoError,
  R,
] {
  @Effect.unsafe_from_js(@ffi.ffi_lazy_effect(ffi_default_provider_mode)).map(fn(
    s : String,
  ) {
    if s == "local" {
      Local
    } else {
      Live
    }
  })
}

///|
/// Determine the effective `ProviderMode` stamped on a persisted state row (`providerMode` or `hasLocalIdentity(attr)` fallback).
///
/// - **Upstream**: `alchemy/ProviderMode.stampedMode`
pub fn stamped_mode(
  provider_mode? : ProviderMode,
  attr? : Json,
) -> ProviderMode {
  let mode_js = match provider_mode {
    Some(Local) => @ffi.js("local")
    Some(Live) => @ffi.js("live")
    None => @ffi.ffi_undefined()
  }
  let attr_js = match attr {
    Some(v) => @ffi.ffi_json_to_js(v)
    None => @ffi.ffi_undefined()
  }
  if ffi_stamped_mode(ffi_stamped_mode_arg(mode_js, attr_js)) == "local" {
    Local
  } else {
    Live
  }
}
