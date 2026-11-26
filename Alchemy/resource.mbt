/// - **Overlay**: Typed Alchemy Resource handles, declarations, bindings, references, and lookups over `alchemy/Resource`.

///|
/// Runtime handle for a declared Alchemy resource instance (`Attributes` phantom type `A`).
#external
pub type Resource[A]

///|
/// Callable resource constructor handle returned by `alchemy/Resource.Resource(type)`.
#external
pub type ResourceClass[A]

///|
#module("alchemy/Resource")
extern "js" fn ffi_resource_ctor(type_name : String, opts : @ffi.Js) -> @ffi.Js = "Resource"

///|
#module("alchemy/Resource")
extern "js" fn ffi_is_resource(v : @ffi.Js) -> Bool = "isResource"

///|
#module("alchemy/Resource")
extern "js" fn ffi_is_resource_of_type(v : @ffi.Js, type_name : String) -> Bool = "isResourceOfType"

///|
extern "js" fn ffi_resource_aliases_opts(
  has_aliases : Bool,
  aliases : FixedArray[String],
) -> @ffi.Js =
  #| (hasAliases, aliases) => hasAliases ? { aliases } : undefined

///|
/// Create a custom Alchemy `ResourceClass[A]` for a resource type identifier (e.g. `"Custom.Bucket"`).
///
/// - **Upstream**: `alchemy/Resource.Resource`
pub fn[A] ResourceClass::make(
  type_name : String,
  aliases~ : ArrayView[String] = [],
) -> ResourceClass[A] {
  let has = aliases.length() > 0
  let opts = ffi_resource_aliases_opts(
    has,
    FixedArray::from_iter(aliases.iter()),
  )
  ffi_resource_ctor(type_name, opts).cast()
}

///|
/// Return the resource `Type` identifier registered on this `ResourceClass`.
///
/// - **Upstream**: `alchemy/Resource.ResourceClass.Type`
pub fn[A] ResourceClass::type_name(self : ResourceClass[A]) -> String {
  @ffi.ffi_to_string(@ffi.ffi_get(@ffi.js(self), "Type"))
}

///|
/// Declare a resource instance of this class inside a Stack program using a typed props object `P`.
///
/// - **Upstream**: `alchemy/Resource.ResourceConstructor`
pub fn[A, P, R] ResourceClass::create(
  self : ResourceClass[A],
  id : String,
  props : P,
) -> @Effect.Effect[Resource[A], @Effect.NoError, R] {
  @Effect.unsafe_from_js(
    @ffi.ffi_call2(@ffi.js(self), @ffi.js(id), @ffi.js(props)),
  )
}

///|
/// Declare a resource instance of this class from a MoonBit `Json` props object.
///
/// - **Extension**: MoonBit JSON props helper in `opraying/alchemy/Alchemy`.
pub fn[A, R] ResourceClass::create_json(
  self : ResourceClass[A],
  id : String,
  props : Json,
) -> @Effect.Effect[Resource[A], @Effect.NoError, R] {
  @Effect.unsafe_from_js(
    @ffi.ffi_call2(@ffi.js(self), @ffi.js(id), @ffi.ffi_json_to_js(props)),
  )
}

///|
/// Declare a zero-prop / default-prop resource instance.
///
/// - **Upstream**: `alchemy/Resource.ResourceConstructor`
pub fn[A, R] ResourceClass::create_empty(
  self : ResourceClass[A],
  id : String,
) -> @Effect.Effect[Resource[A], @Effect.NoError, R] {
  @Effect.unsafe_from_js(@ffi.ffi_call1(@ffi.js(self), @ffi.js(id)))
}

///|
/// Build a lazy reference effect pointing at another deployed resource instance of this class.
///
/// - **Upstream**: `alchemy/Resource.ResourceClass.ref`
pub fn[A, R] ResourceClass::ref_(
  self : ResourceClass[A],
  id : String,
  stack? : String,
  stage? : String,
) -> @Effect.Effect[Resource[A], @Effect.NoError, R] {
  @Effect.unsafe_from_js(
    @ffi.ffi_method2(
      @ffi.js(self),
      "ref",
      @ffi.js(id),
      ffi_ref_opts(stack, stage),
    ),
  )
}

///|
/// Look up an externally managed resource instance by its lookup key (`ResourceClass.lookup`).
///
/// - **Upstream**: `alchemy/Resource.ResourceClass.lookup`
pub fn[A, K] ResourceClass::lookup(
  self : ResourceClass[A],
  key : K,
) -> Resource[A] {
  @ffi.ffi_method1(@ffi.js(self), "lookup", @ffi.js(key)).cast()
}

///|
/// Return the resource's `Type` string (e.g. `"AWS.S3.Bucket"`).
///
/// - **Upstream**: `alchemy/Resource.ResourceLike.Type`
pub fn[A] Resource::type_name(self : Resource[A]) -> String {
  @ffi.ffi_to_string(@ffi.ffi_get(@ffi.js(self), "Type"))
}

///|
/// Return the resource's slash-qualified `FQN`.
///
/// - **Upstream**: `alchemy/Resource.ResourceLike.FQN`
pub fn[A] Resource::fqn(self : Resource[A]) -> String {
  @ffi.ffi_to_string(@ffi.ffi_get(@ffi.js(self), "FQN"))
}

///|
/// Return the resource's local `LogicalId`.
///
/// - **Upstream**: `alchemy/Resource.ResourceLike.LogicalId`
pub fn[A] Resource::logical_id(self : Resource[A]) -> String {
  @ffi.ffi_to_string(@ffi.ffi_get(@ffi.js(self), "LogicalId"))
}

///|
/// Return the resource's declared `Props` converted to MoonBit `Json`.
///
/// - **Upstream**: `alchemy/Resource.ResourceLike.Props`
pub fn[A] Resource::props_json(self : Resource[A]) -> Json {
  @ffi.ffi_js_to_json(@ffi.ffi_get(@ffi.js(self), "Props"))
}

///|
/// Convert a `Resource[A]` into an explicit `Output[A, NoEnv]` expression.
///
/// - **Upstream**: `alchemy/Output.of`
pub fn[A] Resource::output(self : Resource[A]) -> Output[A, @Effect.NoEnv] {
  Output::of(self)
}

///|
/// Access a named attribute of a declared resource as an `Output[T, NoEnv]`.
///
/// - **Upstream**: `alchemy/Resource.Resource`
pub fn[A, T] Resource::attr(
  self : Resource[A],
  name : String,
) -> Output[T, @Effect.NoEnv] {
  @ffi.ffi_get(@ffi.js(self), name).cast()
}

///|
/// Attach a binding entry `(sid, data)` onto this resource (`resource.bind(sid, data)`).
///
/// - **Upstream**: `alchemy/Resource.Resource.bind`
pub fn[A, R] Resource::bind_json(
  self : Resource[A],
  sid : String,
  data : Json,
) -> @Effect.Effect[Unit, @Effect.NoError, R] {
  @Effect.unsafe_from_js(
    @ffi.ffi_method2(
      @ffi.js(self),
      "bind",
      @ffi.js(sid),
      @ffi.ffi_json_to_js(data),
    ),
  )
}

///|
/// Return `true` if `value` is an Alchemy `Resource`.
///
/// - **Upstream**: `alchemy/Resource.isResource`
pub fn[T] is_resource(value : T) -> Bool {
  ffi_is_resource(@ffi.js(value))
}

///|
/// Return `true` if `value` is an Alchemy `Resource` of exact `type_name`.
///
/// - **Upstream**: `alchemy/Resource.isResourceOfType`
pub fn[T] is_resource_of_type(value : T, type_name : String) -> Bool {
  ffi_is_resource_of_type(@ffi.js(value), type_name)
}
