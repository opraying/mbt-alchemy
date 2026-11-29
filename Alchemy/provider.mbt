/// - **Overlay**: Provider tags, typed lifecycle inputs, `Provider::succeed`/`effect`, and `ProviderCollection` over `alchemy/Provider`.

///|
/// Context marker representing a registered `Provider` layer for resource attributes type `A`.
#external
pub type ProviderTag[A]

///|
/// Opaque runtime handle to an Alchemy `ProviderService`.
#external
pub type ProviderService[A]

///|
/// Input passed to a provider's `diff` handler.
#external
pub type DiffInput[P, A]

///|
/// Return the resource logical id in `diff`.
///
/// - **Upstream**: `alchemy/Provider.ProviderService.diff`
pub fn[P, A] DiffInput::id(self : DiffInput[P, A]) -> String {
  @ffi.ffi_to_string(@ffi.ffi_get(@ffi.js(self), "id"))
}

///|
/// Return the previous props `olds` as JSON, if present.
///
/// - **Upstream**: `alchemy/Provider.ProviderService.diff`
pub fn[P, A] DiffInput::olds_json(self : DiffInput[P, A]) -> Json? {
  let v = @ffi.ffi_get(@ffi.js(self), "olds")
  if @ffi.ffi_is_nullish(v) {
    None
  } else {
    Some(@ffi.ffi_js_to_json(v))
  }
}

///|
/// Return the desired props `news` as JSON.
///
/// - **Upstream**: `alchemy/Provider.ProviderService.diff`
pub fn[P, A] DiffInput::news_json(self : DiffInput[P, A]) -> Json {
  @ffi.ffi_js_to_json(@ffi.ffi_get(@ffi.js(self), "news"))
}

///|
/// Return the raw desired props `news` typed as `P`.
///
/// - **Extension**: Typed accessor helper in `opraying/alchemy/Alchemy`.
pub fn[P, A] DiffInput::news(self : DiffInput[P, A]) -> P {
  @ffi.ffi_get(@ffi.js(self), "news").cast()
}

///|
/// Return the previously persisted output attributes `output`, if present.
///
/// - **Upstream**: `alchemy/Provider.ProviderService.diff`
pub fn[P, A] DiffInput::output(self : DiffInput[P, A]) -> A? {
  let v = @ffi.ffi_get(@ffi.js(self), "output")
  if @ffi.ffi_is_nullish(v) {
    None
  } else {
    Some(v.cast())
  }
}

///|
/// Input passed to a provider's `read` handler.
#external
pub type ReadInput[P, A]

///|
/// Return the logical id in `read`.
///
/// - **Upstream**: `alchemy/Provider.ProviderService.read`
pub fn[P, A] ReadInput::id(self : ReadInput[P, A]) -> String {
  @ffi.ffi_to_string(@ffi.ffi_get(@ffi.js(self), "id"))
}

///|
/// Return the FQN in `read`.
///
/// - **Upstream**: `alchemy/Provider.ProviderService.read`
pub fn[P, A] ReadInput::fqn(self : ReadInput[P, A]) -> String {
  @ffi.ffi_to_string(@ffi.ffi_get(@ffi.js(self), "fqn"))
}

///|
/// Return the instance token in `read`.
///
/// - **Upstream**: `alchemy/Provider.ProviderService.read`
pub fn[P, A] ReadInput::instance_id(self : ReadInput[P, A]) -> String {
  @ffi.ffi_to_string(@ffi.ffi_get(@ffi.js(self), "instanceId"))
}

///|
/// Return the prior output attributes in `read`, if present.
///
/// - **Upstream**: `alchemy/Provider.ProviderService.read`
pub fn[P, A] ReadInput::output(self : ReadInput[P, A]) -> A? {
  let v = @ffi.ffi_get(@ffi.js(self), "output")
  if @ffi.ffi_is_nullish(v) {
    None
  } else {
    Some(v.cast())
  }
}

///|
/// Input passed to a provider's `reconcile` handler.
#external
pub type ReconcileInput[P, A]

///|
/// Return the logical id in `reconcile`.
///
/// - **Upstream**: `alchemy/Provider.ProviderService.reconcile`
pub fn[P, A] ReconcileInput::id(self : ReconcileInput[P, A]) -> String {
  @ffi.ffi_to_string(@ffi.ffi_get(@ffi.js(self), "id"))
}

///|
/// Return the slash-qualified FQN in `reconcile`.
///
/// - **Upstream**: `alchemy/Provider.ProviderService.reconcile`
pub fn[P, A] ReconcileInput::fqn(self : ReconcileInput[P, A]) -> String {
  @ffi.ffi_to_string(@ffi.ffi_get(@ffi.js(self), "fqn"))
}

///|
/// Return the random physical instance token in `reconcile`.
///
/// - **Upstream**: `alchemy/Provider.ProviderService.reconcile`
pub fn[P, A] ReconcileInput::instance_id(self : ReconcileInput[P, A]) -> String {
  @ffi.ffi_to_string(@ffi.ffi_get(@ffi.js(self), "instanceId"))
}

///|
/// Return the desired `news` props typed as `P`.
///
/// - **Upstream**: `alchemy/Provider.ProviderService.reconcile`
pub fn[P, A] ReconcileInput::news(self : ReconcileInput[P, A]) -> P {
  @ffi.ffi_get(@ffi.js(self), "news").cast()
}

///|
/// Return the desired `news` props converted to `Json`.
///
/// - **Extension**: JSON accessor helper in `opraying/alchemy/Alchemy`.
pub fn[P, A] ReconcileInput::news_json(self : ReconcileInput[P, A]) -> Json {
  @ffi.ffi_js_to_json(@ffi.ffi_get(@ffi.js(self), "news"))
}

///|
/// Return the prior `olds` props as JSON, if present.
///
/// - **Upstream**: `alchemy/Provider.ProviderService.reconcile`
pub fn[P, A] ReconcileInput::olds_json(self : ReconcileInput[P, A]) -> Json? {
  let v = @ffi.ffi_get(@ffi.js(self), "olds")
  if @ffi.ffi_is_nullish(v) {
    None
  } else {
    Some(@ffi.ffi_js_to_json(v))
  }
}

///|
/// Return the prior output attributes `output`, if present.
///
/// - **Upstream**: `alchemy/Provider.ProviderService.reconcile`
pub fn[P, A] ReconcileInput::output(self : ReconcileInput[P, A]) -> A? {
  let v = @ffi.ffi_get(@ffi.js(self), "output")
  if @ffi.ffi_is_nullish(v) {
    None
  } else {
    Some(v.cast())
  }
}

///|
/// Return the scoped progress reporting session (`session`).
///
/// - **Upstream**: `alchemy/Provider.ProviderService.reconcile`
pub fn[P, A] ReconcileInput::session(
  self : ReconcileInput[P, A],
) -> ScopedPlanStatusSession {
  @ffi.ffi_get(@ffi.js(self), "session").cast()
}

///|
/// Return the attached resource bindings decoded as a `Json` array.
///
/// - **Upstream**: `alchemy/Provider.ProviderService.reconcile`
pub fn[P, A] ReconcileInput::bindings_json(self : ReconcileInput[P, A]) -> Json {
  @ffi.ffi_js_to_json(@ffi.ffi_get(@ffi.js(self), "bindings"))
}

///|
/// Input passed to a provider's `delete` handler.
#external
pub type DeleteInput[P, A]

///|
/// Return the logical id in `delete`.
///
/// - **Upstream**: `alchemy/Provider.ProviderService.delete`
pub fn[P, A] DeleteInput::id(self : DeleteInput[P, A]) -> String {
  @ffi.ffi_to_string(@ffi.ffi_get(@ffi.js(self), "id"))
}

///|
/// Return the FQN in `delete`.
///
/// - **Upstream**: `alchemy/Provider.ProviderService.delete`
pub fn[P, A] DeleteInput::fqn(self : DeleteInput[P, A]) -> String {
  @ffi.ffi_to_string(@ffi.ffi_get(@ffi.js(self), "fqn"))
}

///|
/// Return the deleted resource's persisted attributes `output`.
///
/// - **Upstream**: `alchemy/Provider.ProviderService.delete`
pub fn[P, A] DeleteInput::output(self : DeleteInput[P, A]) -> A {
  @ffi.ffi_get(@ffi.js(self), "output").cast()
}

///|
/// Return the deleted resource's persisted attributes decoded as `Json`.
///
/// - **Extension**: JSON accessor helper in `opraying/alchemy/Alchemy`.
pub fn[P, A] DeleteInput::output_json(self : DeleteInput[P, A]) -> Json {
  @ffi.ffi_js_to_json(@ffi.ffi_get(@ffi.js(self), "output"))
}

///|
/// Return whether destructive `force` cleanup (e.g. `alchemy unsafe nuke`) was requested.
///
/// - **Upstream**: `alchemy/Provider.ProviderService.delete`
pub fn[P, A] DeleteInput::force(self : DeleteInput[P, A]) -> Bool {
  @ffi.ffi_to_bool(@ffi.ffi_get(@ffi.js(self), "force"))
}

///|
/// Return the scoped progress session for `delete`.
///
/// - **Upstream**: `alchemy/Provider.ProviderService.delete`
pub fn[P, A] DeleteInput::session(
  self : DeleteInput[P, A],
) -> ScopedPlanStatusSession {
  @ffi.ffi_get(@ffi.js(self), "session").cast()
}

///|
#module("alchemy/Provider")
extern "js" fn ffi_provider_succeed(
  cls : @ffi.Js,
  service : @ffi.Js,
) -> @ffi.Js = "succeed"

///|
#module("alchemy/Provider")
extern "js" fn ffi_provider_effect(cls : @ffi.Js, eff : @ffi.Js) -> @ffi.Js = "effect"

///|
#module("alchemy/Provider")
extern "js" fn ffi_find_provider_by_type(type_name : String) -> @ffi.Js = "findProviderByType"

///|
extern "js" fn ffi_build_provider_service(
  reconcile_fn : (@ffi.Js) -> @ffi.Js,
  delete_fn : (@ffi.Js) -> @ffi.Js,
  has_diff : Bool,
  diff_fn : (@ffi.Js) -> @ffi.Js,
  has_read : Bool,
  read_fn : (@ffi.Js) -> @ffi.Js,
) -> @ffi.Js =
  #| (reconcileFn, deleteFn, hasDiff, diffFn, hasRead, readFn) => {
  #|   const svc = {
  #|     reconcile: (input) => reconcileFn(input),
  #|     delete: (input) => deleteFn(input),
  #|     list: () => ({ _id: "Effect", pipe: undefined }) && undefined,
  #|   };
  #|   delete svc.list;
  #|   if (hasDiff) svc.diff = (input) => diffFn(input);
  #|   if (hasRead) svc.read = (input) => readFn(input);
  #|   return svc;
  #| }

///|
/// Build a synchronous `Provider` layer for `cls` from MoonBit lifecycle callbacks (`E = @Effect.NoError`).
///
/// - **Upstream**: `alchemy/Provider.succeed`
pub fn[P, A, RIn] ProviderTag::succeed(
  cls : ResourceClass[A],
  reconcile~ : (ReconcileInput[P, A]) -> @Effect.Effect[
    A,
    @Effect.NoError,
    @Effect.NoEnv,
  ],
  delete~ : (DeleteInput[P, A]) -> @Effect.Effect[
    Unit,
    @Effect.NoError,
    @Effect.NoEnv,
  ],
  diff? : (DiffInput[P, A]) -> @Effect.Effect[
    DiffAction?,
    @Effect.NoError,
    @Effect.NoEnv,
  ],
  read? : (ReadInput[P, A]) -> @Effect.Effect[
    A?,
    @Effect.NoError,
    @Effect.NoEnv,
  ],
) -> @Effect.Layer[@Effect.Provided[ProviderOf[A]], @Effect.NoError, RIn] {
  let has_diff = diff is Some(_)
  let diff_handler : (@ffi.Js) -> @ffi.Js = match diff {
    Some(f) =>
      fn(input) {
        let eff = f(input.cast()).map(fn(opt) {
          match opt {
            None => @ffi.ffi_undefined()
            Some(d) => diff_to_js_raw(d)
          }
        })
        @ffi.js(eff)
      }
    None => fn(_) { @ffi.ffi_undefined() }
  }
  let has_read = read is Some(_)
  let read_handler : (@ffi.Js) -> @ffi.Js = match read {
    Some(f) =>
      fn(input) {
        let eff = f(input.cast()).map(fn(opt) {
          match opt {
            None => @ffi.ffi_undefined()
            Some(a) => @ffi.js(a)
          }
        })
        @ffi.js(eff)
      }
    None => fn(_) { @ffi.ffi_undefined() }
  }
  let svc = ffi_build_provider_service(
    fn(input) { @ffi.js(reconcile(input.cast())) },
    fn(input) { @ffi.js(delete(input.cast())) },
    has_diff,
    diff_handler,
    has_read,
    read_handler,
  )
  @Effect.unsafe_layer_from_js(ffi_provider_succeed(@ffi.js(cls), svc))
}

///|
/// Build a synchronous `Provider` layer with JSON props (`P = Json`, `A = Json`), converting MoonBit `Json` to/from plain JS objects.
///
/// - **Extension**: JSON provider builder helper in `opraying/alchemy/Alchemy`.
pub fn[RIn] ProviderTag::succeed_json(
  cls : ResourceClass[Json],
  reconcile~ : (ReconcileInput[Json, Json]) -> @Effect.Effect[
    Json,
    @Effect.NoError,
    @Effect.NoEnv,
  ],
  delete~ : (DeleteInput[Json, Json]) -> @Effect.Effect[
    Unit,
    @Effect.NoError,
    @Effect.NoEnv,
  ],
  diff? : (DiffInput[Json, Json]) -> @Effect.Effect[
    DiffAction?,
    @Effect.NoError,
    @Effect.NoEnv,
  ],
  read? : (ReadInput[Json, Json]) -> @Effect.Effect[
    Json?,
    @Effect.NoError,
    @Effect.NoEnv,
  ],
) -> @Effect.Layer[@Effect.Provided[ProviderOf[Json]], @Effect.NoError, RIn] {
  let has_diff = diff is Some(_)
  let diff_handler : (@ffi.Js) -> @ffi.Js = match diff {
    Some(f) =>
      fn(input) {
        let eff = f(input.cast()).map(fn(opt) {
          match opt {
            None => @ffi.ffi_undefined()
            Some(d) => diff_to_js_raw(d)
          }
        })
        @ffi.js(eff)
      }
    None => fn(_) { @ffi.ffi_undefined() }
  }
  let has_read = read is Some(_)
  let read_handler : (@ffi.Js) -> @ffi.Js = match read {
    Some(f) =>
      fn(input) {
        let eff = f(input.cast()).map(fn(opt) {
          match opt {
            None => @ffi.ffi_undefined()
            Some(j) => @ffi.ffi_json_to_js(j)
          }
        })
        @ffi.js(eff)
      }
    None => fn(_) { @ffi.ffi_undefined() }
  }
  let svc = ffi_build_provider_service(
    fn(input) {
      let eff = reconcile(input.cast()).map(fn(j) { @ffi.ffi_json_to_js(j) })
      @ffi.js(eff)
    },
    fn(input) { @ffi.js(delete(input.cast())) },
    has_diff,
    diff_handler,
    has_read,
    read_handler,
  )
  @Effect.unsafe_layer_from_js(ffi_provider_succeed(@ffi.js(cls), svc))
}

///|
/// Build an effectful `Provider` layer for `cls` whose lifecycle handlers are assembled by an `Effect`.
///
/// - **Upstream**: `alchemy/Provider.effect`
pub fn[P, A, E, RBuild, RIn] ProviderTag::effect(
  cls : ResourceClass[A],
  build : @Effect.Effect[
    (
      (ReconcileInput[P, A]) -> @Effect.Effect[A, E, @Effect.NoEnv],
      (DeleteInput[P, A]) -> @Effect.Effect[Unit, E, @Effect.NoEnv],
    ),
    E,
    RBuild,
  ],
) -> @Effect.Layer[@Effect.Provided[ProviderOf[A]], E, RIn] {
  let eff = build.map(fn(pair) {
    let (reconcile, delete) = pair
    ffi_build_provider_service(
      fn(input) { @ffi.js(reconcile(input.cast())) },
      fn(input) { @ffi.js(delete(input.cast())) },
      false,
      fn(_) { @ffi.ffi_undefined() },
      false,
      fn(_) { @ffi.ffi_undefined() },
    )
  })
  @Effect.unsafe_layer_from_js(ffi_provider_effect(@ffi.js(cls), @ffi.js(eff)))
}

///|
/// Look up a registered `ProviderService[A]` from context by `type_name`.
///
/// - **Upstream**: `alchemy/Provider.findProviderByType`
pub fn[A, R] find_provider_by_type(
  type_name : String,
) -> @Effect.Effect[ProviderService[A], AlchemyError, R] {
  let raw : @Effect.Effect[ProviderService[A], @Effect.RawError, R] = @Effect.unsafe_from_js(
    ffi_find_provider_by_type(type_name),
  )
  decode_alchemy_error(raw)
}

///|
/// Collection of providers keyed by resource type (e.g. `AWS`, `Cloudflare`, `Docker`).
#external
pub type ProviderCollection

///|
#module("alchemy/Provider")
extern "js" fn ffi_collection_get(col : @ffi.Js, type_name : String) -> @ffi.Js = "ProviderCollection"

///|
extern "js" fn ffi_collection_empty() -> @ffi.Js =
  #| () => ({ kind: "ProviderCollection", get: () => undefined, providers: {} })

///|
/// Construct an empty `ProviderCollection` lookup container (`get_provider` always returns `None`).
///
/// - **Extension**: empty `ProviderCollection` constructor for tests and offline composition.
pub fn ProviderCollection::empty() -> ProviderCollection {
  ffi_collection_empty().cast()
}

///|
/// Look up the provider registered inside a collection for a given resource type.
///
/// - **Upstream**: `alchemy/Provider.ProviderCollectionService.get`
pub fn[A] ProviderCollection::get_provider(
  self : ProviderCollection,
  type_name : String,
) -> ProviderService[A]? {
  let _ = ffi_collection_get
  let v = @ffi.ffi_method1(@ffi.js(self), "get", @ffi.js(type_name))
  if @ffi.ffi_is_nullish(v) {
    None
  } else {
    Some(v.cast())
  }
}
