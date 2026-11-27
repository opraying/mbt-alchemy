/// - **Overlay**: Core Effect context tags (`Stage`, `AlchemyContext`, `Namespace`, `ResourceContext`, `Artifacts`) matching upstream Alchemy v2 service keys.

///|
/// The deployment stage name (`"dev"`, `"prod"`, `"pr-123"`, ...) bound to Effect Context key `"Stage"`.
#external
pub type Stage

///|
pub impl @Effect.ServiceTag for Stage with fn service_id() {
  "Stage"
}

///|
pub extend Stage with @Effect.ServiceTag::{service_id}

///|
/// Capability proof that `Stage` is present in `R`.
pub(open) trait HasStage {
  fn stage_cap(Self) -> @Effect.Provided[Stage]
}

///|
pub impl HasStage for @Effect.Provided[Stage] with fn stage_cap(self) {
  self
}

///|
/// Construct a `Stage` value from a stage name string.
///
/// - **Upstream**: `alchemy/Stage.Stage`
pub fn Stage::make(name : String) -> Stage {
  @ffi.js(name).cast()
}

///|
/// Read the underlying string of a `Stage`.
///
/// - **Extension**: MoonBit accessor helper in `opraying/alchemy/Alchemy`.
pub fn Stage::value(self : Stage) -> String {
  @ffi.ffi_to_string(@ffi.js(self))
}

///|
pub impl Show for Stage with fn output(self, logger) {
  logger.write_string(self.value())
}

///|
pub extend Stage with Show::{to_string, output}

///|
/// Read the active `Stage` from the Effect Context.
///
/// - **Upstream**: `alchemy/Stage.Stage`
pub fn[E, R : HasStage] stage() -> @Effect.Effect[Stage, E, R] {
  @Effect.service(HasStage::stage_cap)
}

///|
/// Build a Layer supplying `Stage`.
///
/// - **Extension**: MoonBit Layer helper in `opraying/alchemy/Alchemy`.
pub fn Stage::layer(
  name : String,
) -> @Effect.Layer[@Effect.Provided[Stage], @Effect.NoError, @Effect.NoEnv] {
  @Effect.Layer::succeed(Stage::make(name))
}

///|
/// Ambient Alchemy execution context (`dotAlchemy`, `dev`, `adopt`, `updateStateStore`) keyed by `"alchemy/Context"`.
#external
pub type AlchemyContext

///|
pub impl @Effect.ServiceTag for AlchemyContext with fn service_id() {
  "alchemy/Context"
}

///|
pub extend AlchemyContext with @Effect.ServiceTag::{service_id}

///|
/// Capability proof that `AlchemyContext` is present in `R`.
pub(open) trait HasAlchemyContext {
  fn alchemy_context_cap(Self) -> @Effect.Provided[AlchemyContext]
}

///|
pub impl HasAlchemyContext for @Effect.Provided[AlchemyContext] with fn alchemy_context_cap(
  self,
) {
  self
}

///|
extern "js" fn ffi_make_alchemy_context(
  dot_alchemy : String,
  dev : Bool,
  adopt : Bool,
  update_state_store : Bool,
) -> @ffi.Js =
  #| (dotAlchemy, dev, adopt, updateStateStore) => ({ dotAlchemy, dev, adopt, updateStateStore })

///|
/// Construct an `AlchemyContext` configuration record.
///
/// - **Upstream**: `alchemy/AlchemyContext.AlchemyContext`
pub fn AlchemyContext::make(
  dot_alchemy~ : String = ".alchemy",
  dev~ : Bool = false,
  adopt~ : Bool = false,
  update_state_store~ : Bool = false,
) -> AlchemyContext {
  ffi_make_alchemy_context(dot_alchemy, dev, adopt, update_state_store).cast()
}

///|
/// Return the `.alchemy` directory path stored in the context.
///
/// - **Extension**: MoonBit accessor helper in `opraying/alchemy/Alchemy`.
pub fn AlchemyContext::dot_alchemy(self : AlchemyContext) -> String {
  @ffi.ffi_to_string(@ffi.ffi_get(@ffi.js(self), "dotAlchemy"))
}

///|
/// Return `true` when running in `alchemy dev` mode.
///
/// - **Extension**: MoonBit accessor helper in `opraying/alchemy/Alchemy`.
pub fn AlchemyContext::is_dev(self : AlchemyContext) -> Bool {
  @ffi.ffi_to_bool(@ffi.ffi_get(@ffi.js(self), "dev"))
}

///|
/// Return `true` when global adoption (`--adopt`) is enabled.
///
/// - **Extension**: MoonBit accessor helper in `opraying/alchemy/Alchemy`.
pub fn AlchemyContext::is_adopt(self : AlchemyContext) -> Bool {
  @ffi.ffi_to_bool(@ffi.ffi_get(@ffi.js(self), "adopt"))
}

///|
/// Read `AlchemyContext` from the Effect Context.
///
/// - **Upstream**: `alchemy/AlchemyContext.AlchemyContext`
pub fn[E, R : HasAlchemyContext] alchemy_context() -> @Effect.Effect[
  AlchemyContext,
  E,
  R,
] {
  @Effect.service(HasAlchemyContext::alchemy_context_cap)
}

///|
/// Build a Layer supplying `AlchemyContext`.
///
/// - **Extension**: MoonBit Layer helper in `opraying/alchemy/Alchemy`.
pub fn AlchemyContext::layer(
  dot_alchemy~ : String = ".alchemy",
  dev~ : Bool = false,
  adopt~ : Bool = false,
  update_state_store~ : Bool = false,
) -> @Effect.Layer[
  @Effect.Provided[AlchemyContext],
  @Effect.NoError,
  @Effect.NoEnv,
] {
  @Effect.Layer::succeed(
    AlchemyContext::make(dot_alchemy~, dev~, adopt~, update_state_store~),
  )
}

///|
extern "js" fn ffi_dot_alchemy_directory() -> @ffi.Js =
  #| () => import("alchemy/AlchemyContext").then((m) => m.dotAlchemyDirectory)

///|
/// Resolve the active `.alchemy` directory (`AlchemyContext` or `ALCHEMY_DIR` or `".alchemy"`).
///
/// - **Upstream**: `alchemy/AlchemyContext.dotAlchemyDirectory`
pub fn[R] dot_alchemy_directory() -> @Effect.Effect[String, @Effect.NoError, R] {
  @Effect.unsafe_from_js(@ffi.ffi_lazy_effect(ffi_dot_alchemy_directory))
}

///|
/// Namespace node handle matching Alchemy's `NamespaceNode` (`"Alchemy/Namespace"`).
#external
pub type NamespaceNode

///|
pub impl @Effect.ServiceTag for NamespaceNode with fn service_id() {
  "Alchemy/Namespace"
}

///|
pub extend NamespaceNode with @Effect.ServiceTag::{service_id}

///|
extern "js" fn ffi_ns_make(id : String, parent : @ffi.Js) -> @ffi.Js =
  #| (Id, Parent) => (Parent === undefined ? { Id } : { Id, Parent })

///|
/// Create a `NamespaceNode` with an optional parent namespace.
///
/// - **Upstream**: `alchemy/Namespace.NamespaceNode`
pub fn NamespaceNode::make(
  id : String,
  parent? : NamespaceNode,
) -> NamespaceNode {
  let p = match parent {
    Some(n) => @ffi.js(n)
    None => @ffi.ffi_undefined()
  }
  ffi_ns_make(id, p).cast()
}

///|
/// Return the segment `Id` of this namespace node.
///
/// - **Extension**: MoonBit accessor helper in `opraying/alchemy/Alchemy`.
pub fn NamespaceNode::id(self : NamespaceNode) -> String {
  @ffi.ffi_to_string(@ffi.ffi_get(@ffi.js(self), "Id"))
}

///|
/// Return the parent `NamespaceNode`, if any.
///
/// - **Extension**: MoonBit accessor helper in `opraying/alchemy/Alchemy`.
pub fn NamespaceNode::parent(self : NamespaceNode) -> NamespaceNode? {
  let p = @ffi.ffi_get(@ffi.js(self), "Parent")
  if @ffi.ffi_is_nullish(p) {
    None
  } else {
    Some(p.cast())
  }
}

///|
/// Compute the full slash-separated FQN from an optional namespace and a logical id.
///
/// - **Upstream**: `alchemy/FQN.toFqn`
#module("alchemy/FQN")
extern "js" fn ffi_to_fqn(ns : @ffi.Js, id : String) -> String = "toFqn"

///|
/// Format the slash-qualified FQN for a `logical_id` under an optional `NamespaceNode`.
///
/// - **Upstream**: `alchemy/FQN.toFqn`
pub fn to_fqn(ns : NamespaceNode?, logical_id : String) -> String {
  let n = match ns {
    Some(v) => @ffi.js(v)
    None => @ffi.ffi_undefined()
  }
  ffi_to_fqn(n, logical_id)
}

///|
/// Separator character used inside Alchemy FQNs (`"/"`).
///
/// - **Upstream**: `alchemy/FQN.FQN_SEPARATOR`
pub let fqn_separator : String = "/"

///|
/// Encode a slash-separated FQN into a filesystem-safe identifier (`"/"` -> `"__"`).
///
/// - **Upstream**: `alchemy/FQN.encodeFqn`
pub fn encode_fqn(fqn : String) -> String {
  ffi_encode_fqn(fqn)
}

///|
/// Decode an encoded filename identifier back into a slash-separated FQN (`"__"` -> `"/"`).
///
/// - **Upstream**: `alchemy/FQN.decodeFqn`
pub fn decode_fqn(filename : String) -> String {
  ffi_decode_fqn(filename)
}

///|
/// Parse an FQN into `(namespace_segments, logical_id)`.
///
/// - **Upstream**: `alchemy/FQN.parseFqn`
pub fn parse_fqn(fqn : String) -> (Array[String], String) {
  let raw = ffi_parse_fqn(fqn)
  let path = Array::from_fixed_array(
    @ffi.ffi_to_fixed_array(@ffi.ffi_get(raw, "path")),
  ).map(fn(x) { (x.cast() : String) })
  let logical_id : String = @ffi.ffi_get(raw, "logicalId").cast()
  (path, logical_id)
}

///|
/// Convert an optional `NamespaceNode` chain into its root-to-leaf segment array.
///
/// - **Upstream**: `alchemy/FQN.toPath`
pub fn namespace_to_path(ns : NamespaceNode?) -> Array[String] {
  let n = match ns {
    Some(v) => @ffi.js(v)
    None => @ffi.ffi_undefined()
  }
  Array::from_fixed_array(@ffi.ffi_to_fixed_array(ffi_fqn_to_path(n))).map(fn(
    x,
  ) {
    (x.cast() : String)
  })
}

///|
/// Reconstruct an optional `NamespaceNode` chain from a slice of namespace ids.
///
/// - **Upstream**: `alchemy/FQN.fromPath`
pub fn namespace_from_path(path : ArrayView[String]) -> NamespaceNode? {
  let arr = @ffi.ffi_array_from_fixed(
    FixedArray::from_iter(path.iter().map(@ffi.js)),
  )
  let node = ffi_fqn_from_path(arr)
  if @ffi.ffi_is_nullish(node) {
    None
  } else {
    Some(node.cast())
  }
}

///|
#module("alchemy/Namespace")
extern "js" fn ffi_ns_push(id : String, eff : @ffi.Js) -> @ffi.Js = "push"

///|
#module("alchemy/Namespace")
extern "js" fn ffi_ns_set(id : String) -> @ffi.Js = "set"

///|
extern "js" fn ffi_ns_current() -> @ffi.Js =
  #| () => import("alchemy/Namespace").then((m) => m.CurrentNamespace)

///|
extern "js" fn ffi_ns_chain() -> @ffi.Js =
  #| () => import("alchemy/Namespace").then((m) => m.CurrentChain)

///|
/// Push a namespace scope onto an effect so declarations inside receive `<id>/...` FQNs.
///
/// - **Upstream**: `alchemy/Namespace.push`
pub fn[A, E, R] namespace_push(
  id : String,
  effect : @Effect.Effect[A, E, R],
) -> @Effect.Effect[A, E, R] {
  ffi_ns_push(id, @ffi.js(effect)).cast()
}

///|
/// Override the ambient namespace to a root namespace segment for an effect.
///
/// - **Upstream**: `alchemy/Namespace.set`
pub fn[A, E, R] namespace_set(
  id : String,
  effect : @Effect.Effect[A, E, R],
) -> @Effect.Effect[A, E, R] {
  @ffi.ffi_call1(ffi_ns_set(id), @ffi.js(effect)).cast()
}

///|
/// Read the current `NamespaceNode?` from context (`None` at root).
///
/// - **Upstream**: `alchemy/Namespace.CurrentNamespace`
pub fn[R] current_namespace() -> @Effect.Effect[
  NamespaceNode?,
  @Effect.NoError,
  R,
] {
  @Effect.unsafe_from_js(@ffi.ffi_lazy_effect(ffi_ns_current)).map(fn(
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
/// Read the active namespace chain from innermost segment to root.
///
/// - **Upstream**: `alchemy/Namespace.CurrentChain`
pub fn[R] current_chain() -> @Effect.Effect[Array[String], @Effect.NoError, R] {
  @Effect.unsafe_from_js(@ffi.ffi_lazy_effect(ffi_ns_chain)).map(fn(v : Json) {
    let fixed : FixedArray[String] = @ffi.js(v).cast()
    Array::from_fixed_array(fixed)
  })
}

///|
/// Per-lifecycle resource metadata injected by the engine (`"ResourceContext"`).
#external
pub type ResourceContext

///|
pub impl @Effect.ServiceTag for ResourceContext with fn service_id() {
  "ResourceContext"
}

///|
pub extend ResourceContext with @Effect.ServiceTag::{service_id}

///|
/// Capability proof that `ResourceContext` is present in `R`.
pub(open) trait HasResourceContext {
  fn resource_context_cap(Self) -> @Effect.Provided[ResourceContext]
}

///|
pub impl HasResourceContext for @Effect.Provided[ResourceContext] with fn resource_context_cap(
  self,
) {
  self
}

///|
/// Return the logical id of the resource currently running a lifecycle op.
///
/// - **Upstream**: `alchemy/ResourceContext.ResourceContext`
pub fn ResourceContext::logical_id(self : ResourceContext) -> String {
  @ffi.ffi_to_string(@ffi.ffi_get(@ffi.js(self), "logicalId"))
}

///|
/// Return the FQN of the resource currently running a lifecycle op.
///
/// - **Upstream**: `alchemy/ResourceContext.ResourceContext`
pub fn ResourceContext::fqn(self : ResourceContext) -> String {
  @ffi.ffi_to_string(@ffi.ffi_get(@ffi.js(self), "fqn"))
}

///|
/// Return the physical instance token of the resource currently running a lifecycle op.
///
/// - **Upstream**: `alchemy/ResourceContext.ResourceContext`
pub fn ResourceContext::instance_id(self : ResourceContext) -> String {
  @ffi.ffi_to_string(@ffi.ffi_get(@ffi.js(self), "instanceId"))
}

///|
/// Return the resource type of the resource currently running a lifecycle op.
///
/// - **Upstream**: `alchemy/ResourceContext.ResourceContext`
pub fn ResourceContext::resource_type(self : ResourceContext) -> String {
  @ffi.ffi_to_string(@ffi.ffi_get(@ffi.js(self), "type"))
}

///|
/// Read the active `ResourceContext` from context.
///
/// - **Upstream**: `alchemy/ResourceContext.ResourceContext`
pub fn[E, R : HasResourceContext] resource_context() -> @Effect.Effect[
  ResourceContext,
  E,
  R,
] {
  @Effect.service(HasResourceContext::resource_context_cap)
}

///|
/// Per-resource ephemeral artifact bag shared across phases of one deploy (`"Artifacts"`).
#external
pub type Artifacts

///|
pub impl @Effect.ServiceTag for Artifacts with fn service_id() {
  "Artifacts"
}

///|
pub extend Artifacts with @Effect.ServiceTag::{service_id}

///|
/// Capability proof that `Artifacts` is present in `R`.
pub(open) trait HasArtifacts {
  fn artifacts_cap(Self) -> @Effect.Provided[Artifacts]
}

///|
pub impl HasArtifacts for @Effect.Provided[Artifacts] with fn artifacts_cap(
  self,
) {
  self
}

///|
/// Read `Artifacts` from the Effect Context.
///
/// - **Upstream**: `alchemy/Artifacts.Artifacts`
pub fn[E, R : HasArtifacts] artifacts() -> @Effect.Effect[Artifacts, E, R] {
  @Effect.service(HasArtifacts::artifacts_cap)
}

///|
/// Retrieve an artifact JSON value by key from this resource's bag.
///
/// - **Upstream**: `alchemy/Artifacts.Artifacts.get`
pub fn[R] Artifacts::get_json(
  self : Artifacts,
  key : String,
) -> @Effect.Effect[Json?, @Effect.NoError, R] {
  @Effect.unsafe_from_js(@ffi.ffi_method1(@ffi.js(self), "get", @ffi.js(key))).map(fn(
      raw : Json,
    ) {
      let j = @ffi.js(raw)
      if @ffi.ffi_is_undefined(j) {
        None
      } else {
        Some(@ffi.ffi_js_to_json(j))
      }
    },
  )
}

///|
/// Store an artifact JSON value by key in this resource's bag.
///
/// - **Upstream**: `alchemy/Artifacts.Artifacts.set`
pub fn[R] Artifacts::set_json(
  self : Artifacts,
  key : String,
  value : Json,
) -> @Effect.Effect[Unit, @Effect.NoError, R] {
  @Effect.unsafe_from_js(
    @ffi.ffi_method2(
      @ffi.js(self),
      "set",
      @ffi.js(key),
      @ffi.ffi_json_to_js(value),
    ),
  )
}

///|
/// Close all acquired Effect `Scope` finalizers around `effect` (`Effect.scoped`).
///
/// - **Upstream**: `effect/Effect.scoped`
pub fn[A, E, R] scoped(
  effect : @Effect.Effect[A, E, R],
) -> @Effect.Effect[A, E, R] {
  @ffi.ffi_effect_scoped(@ffi.js(effect)).cast()
}

///|
/// Delete an artifact entry by key.
///
/// - **Upstream**: `alchemy/Artifacts.Artifacts.delete`
pub fn[R] Artifacts::delete(
  self : Artifacts,
  key : String,
) -> @Effect.Effect[Unit, @Effect.NoError, R] {
  @Effect.unsafe_from_js(
    @ffi.ffi_method1(@ffi.js(self), "delete", @ffi.js(key)),
  )
}
