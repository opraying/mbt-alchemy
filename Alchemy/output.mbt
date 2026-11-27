/// - **Overlay**: Lazy deploy-time expression DAG over `alchemy/Output`.

///|
/// A lazy deploy-time expression yielding `A` with environment requirements `Req`.
#external
pub type Output[A, Req]

///|
#module("alchemy/Output")
extern "js" fn ffi_output_of(resource : @ffi.Js) -> @ffi.Js = "of"

///|
#module("alchemy/Output")
extern "js" fn ffi_output_literal(value : @ffi.Js) -> @ffi.Js = "literal"

///|
#module("alchemy/Output")
extern "js" fn ffi_output_as_output(value : @ffi.Js) -> @ffi.Js = "asOutput"

///|
#module("alchemy/Output")
extern "js" fn ffi_output_from_effect(eff : @ffi.Js) -> @ffi.Js = "fromEffect"

///|
#module("alchemy/Output")
extern "js" fn ffi_output_is_output(value : @ffi.Js) -> Bool = "isOutput"

///|
#module("alchemy/Output")
extern "js" fn ffi_output_is_expr(value : @ffi.Js) -> Bool = "isExpr"

///|
#module("alchemy/Output")
extern "js" fn ffi_output_map(
  out : @ffi.Js,
  f : (@ffi.Js) -> @ffi.Js,
) -> @ffi.Js = "map"

///|
#module("alchemy/Output")
extern "js" fn ffi_output_flat_map(
  out : @ffi.Js,
  f : (@ffi.Js) -> @ffi.Js,
) -> @ffi.Js = "flatMap"

///|
#module("alchemy/Output")
extern "js" fn ffi_output_map_effect(
  f : (@ffi.Js) -> @ffi.Js,
) -> (@ffi.Js) -> @ffi.Js = "mapEffect"

///|
/// `Output.all` is variadic; a `#module` extern binds the function itself, so the arity is
/// fixed here and wider combinations nest pairs (each `AllExpr` keeps its upstream edges).
#module("alchemy/Output")
extern "js" fn ffi_output_all2(a : @ffi.Js, b : @ffi.Js) -> @ffi.Js = "all"

///|
#module("alchemy/Output")
extern "js" fn ffi_output_named(out : @ffi.Js, name : String) -> @ffi.Js = "named"

///|
#module("alchemy/Output")
extern "js" fn ffi_output_evaluate(
  out : @ffi.Js,
  upstream : @ffi.Js,
) -> @ffi.Js = "evaluate"

///|
#module("alchemy/Output")
extern "js" fn ffi_output_upstream(out : @ffi.Js) -> @ffi.Js = "upstream"

///|
#module("alchemy/Output")
extern "js" fn ffi_output_stack_ref(stack : String, opts : @ffi.Js) -> @ffi.Js = "stackRef"

///|
#module("alchemy/Ref")
extern "js" fn ffi_make_ref(
  id : String,
  opts : @ffi.Js,
  type_name : String?,
) -> @ffi.Js = "ref"

///|
extern "js" fn ffi_ref_opts(stack : String?, stage : String?) -> @ffi.Js =
  #| (stack, stage) => {
  #|   const opts = {};
  #|   if (stack !== undefined) opts.stack = stack;
  #|   if (stage !== undefined) opts.stage = stage;
  #|   return opts;
  #| }

///|
/// Construct a constant `Output[A, R]`.
///
/// - **Upstream**: `alchemy/Output.literal`
pub fn[A, R] Output::literal(value : A) -> Output[A, R] {
  ffi_output_literal(@ffi.js(value)).cast()
}

///|
/// Lift a Resource handle into its explicit `Output[A, R]` expression.
///
/// - **Upstream**: `alchemy/Output.of`
pub fn[A, R] Output::of(resource : Resource[A]) -> Output[A, R] {
  ffi_output_of(@ffi.js(resource)).cast()
}

///|
/// Convert a literal value or Output into an `Output[A, R]`.
///
/// - **Upstream**: `alchemy/Output.asOutput`
pub fn[A, R] Output::as_output(value : A) -> Output[A, R] {
  ffi_output_as_output(@ffi.js(value)).cast()
}

///|
/// Lift a plan-time `Effect` into an inert `Output[A, R]`.
///
/// - **Upstream**: `alchemy/Output.fromEffect`
pub fn[A, R] Output::from_effect(
  effect : @Effect.Effect[A, @Effect.NoError, R],
) -> Output[A, R] {
  ffi_output_from_effect(@ffi.js(effect)).cast()
}

///|
/// Return `true` when the runtime value is an Alchemy `Output`.
///
/// - **Upstream**: `alchemy/Output.isOutput`
pub fn[T] is_output(value : T) -> Bool {
  ffi_output_is_output(@ffi.js(value))
}

///|
/// Return `true` when the runtime value is an internal Alchemy `Expr`.
///
/// - **Upstream**: `alchemy/Output.isExpr`
pub fn[T] is_expr(value : T) -> Bool {
  ffi_output_is_expr(@ffi.js(value))
}

///|
/// Project a named attribute property out of an `Output`.
///
/// - **Upstream**: `alchemy/Output.PropExpr`
pub fn[A, B, Req] Output::prop(
  self : Output[A, Req],
  name : String,
) -> Output[B, Req] {
  @ffi.ffi_get(@ffi.js(self), name).cast()
}

///|
/// Transform an `Output`'s resolved value with a pure MoonBit function.
///
/// - **Upstream**: `alchemy/Output.map`
pub fn[A, B, Req] Output::map(
  self : Output[A, Req],
  f : (A) -> B,
) -> Output[B, Req] {
  ffi_output_map(@ffi.js(self), fn(a) { @ffi.js(f(a.cast())) }).cast()
}

///|
/// Chain another `Output` derived from this `Output`'s resolved value.
///
/// - **Upstream**: `alchemy/Output.flatMap`
pub fn[A, B, Req] Output::flat_map(
  self : Output[A, Req],
  f : (A) -> Output[B, Req],
) -> Output[B, Req] {
  ffi_output_flat_map(@ffi.js(self), fn(a) { @ffi.js(f(a.cast())) }).cast()
}

///|
/// Transform an `Output`'s resolved value with an `Effect`.
///
/// - **Upstream**: `alchemy/Output.mapEffect`
pub fn[A, B, Req, Req2] Output::map_effect(
  self : Output[A, Req],
  f : (A) -> @Effect.Effect[B, @Effect.NoError, Req2],
) -> Output[B, Req] {
  let mapper = ffi_output_map_effect(fn(a) { @ffi.js(f(a.cast())) })
  @ffi.ffi_call1(@ffi.js(mapper), @ffi.js(self)).cast()
}

///|
/// Attach an explicit binding identifier to an `Output` expression (`Output.named`).
///
/// - **Upstream**: `alchemy/Output.named`
pub fn[A, Req] Output::named(
  self : Output[A, Req],
  name : String,
) -> Output[A, Req] {
  ffi_output_named(@ffi.js(self), name).cast()
}

///|
/// Combine an array of `Output[A, Req]` into `Output[Array[A], Req]`.
///
/// - **Upstream**: `alchemy/Output.all`
pub fn[A, Req] Output::all(
  outputs : ArrayView[Output[A, Req]],
) -> Output[Array[A], Req] {
  let mut acc : Output[Array[A], Req] = Output::literal([])
  for output in outputs {
    acc = acc.zip_with(output, fn(xs, x) {
      let ys = xs.copy()
      ys.push(x)
      ys
    })
  }
  acc
}

///|
/// Combine two `Output`s into one yielding both resolved values. Upstream dependencies of both
/// sides are kept, so a resource fed `a.zip(b)` waits for both producers.
///
/// - **Extension**: typed pairwise form of `alchemy/Output.all`.
pub fn[A, B, Req] Output::zip(
  self : Output[A, Req],
  other : Output[B, Req],
) -> Output[(A, B), Req] {
  ffi_output_map(ffi_output_all2(@ffi.js(self), @ffi.js(other)), fn(xs) {
    let pair : FixedArray[@ffi.Js] = xs.cast()
    let a : A = pair[0].cast()
    let b : B = pair[1].cast()
    @ffi.js((a, b))
  }).cast()
}

///|
/// Combine two `Output`s with a pure function of both resolved values.
///
/// ```mbt nocheck
/// let url = host.zip_with(port, fn(h, p) { "https://\{h}:\{p}" })
/// ```
///
/// - **Extension**: `Output::zip` followed by `Output::map`.
pub fn[A, B, C, Req] Output::zip_with(
  self : Output[A, Req],
  other : Output[B, Req],
  f : (A, B) -> C,
) -> Output[C, Req] {
  self.zip(other).map(fn(ab) { f(ab.0, ab.1) })
}

///|
/// Concatenate string `Output`s (`Output.interpolate` without a template): the MoonBit
/// counterpart of an upstream template literal over outputs.
///
/// ```mbt nocheck
/// let arn = Output::concat([
///   Output::literal("arn:aws:s3:::"),
///   bucket.bucket_name(),
/// ])
/// ```
///
/// - **Extension**: string form of `alchemy/Output.all`.
pub fn[Req] Output::concat(
  parts : ArrayView[Output[String, Req]],
) -> Output[String, Req] {
  Output::all(parts).map(fn(xs) { xs.join("") })
}

///|
/// `a + b` on outputs adds their resolved values: `bucket.bucket_name() + Output::literal("-backup")`
/// for strings, sums for numbers.
pub impl[A : Add, Req] Add for Output[A, Req] with fn add(self, other) {
  self.zip_with(other, A::add)
}

///|
/// Build a cross-stack or forward reference `Output[A, NoEnv]` for a resource id.
///
/// - **Upstream**: `alchemy/Ref.ref`
pub fn[A, Req] Output::ref_(
  id : String,
  type_name? : String,
  stack? : String,
  stage? : String,
) -> Output[A, Req] {
  let r = ffi_make_ref(id, ffi_ref_opts(stack, stage), type_name)
  ffi_output_of(r).cast()
}

///|
/// Build a lazy reference to another Stack's persisted output (`Output.stackRef`).
///
/// - **Upstream**: `alchemy/Output.stackRef`
pub fn[A, R] stack_ref(
  stack : String,
  stage? : String,
) -> @Effect.Effect[Output[A, @Effect.NoEnv], @Effect.NoError, R] {
  @Effect.unsafe_from_js(ffi_output_stack_ref(stack, ffi_ref_opts(None, stage)))
}

///|
/// Return the list of upstream FQNs referenced by `output`.
///
/// - **Upstream**: `alchemy/Output.upstream`
pub fn[A, Req] Output::upstream_fqns(self : Output[A, Req]) -> Array[String] {
  let rec = ffi_output_upstream(@ffi.js(self))
  Array::from_fixed_array(@ffi.ffi_record_keys(rec))
}

///|
/// Evaluate an `Output[A, Req]` against an upstream FQN->attributes map.
///
/// - **Upstream**: `alchemy/Output.evaluate`
pub fn[A, Req, R] Output::evaluate_json(
  self : Output[A, Req],
  upstream : Json,
) -> @Effect.Effect[A, AlchemyError, R] {
  let raw : @Effect.Effect[A, @Effect.RawError, R] = @Effect.unsafe_from_js(
    ffi_output_evaluate(@ffi.js(self), @ffi.ffi_json_to_js(upstream)),
  )
  decode_alchemy_error(raw)
}

///|
/// Return `true` when `value` contains any `Resource` or `Output` expression (`alchemy/Output.hasOutputs`).
///
/// - **Upstream**: `alchemy/Output.hasOutputs`
pub fn[T] has_outputs(value : T) -> Bool {
  ffi_has_outputs(@ffi.js(value))
}

///|
/// Re-type an `Output[A, Req]` expression as `Output[B, Req]`.
///
/// - **Upstream**: `alchemy/Output.asOutput`
pub fn[A, B, Req] Output::as_type(self : Output[A, Req]) -> Output[B, Req] {
  @ffi.js(self).cast()
}

///|
/// Evaluate `output` when all of its upstream FQNs are present in `upstream`,
/// returning `None` if it remains an unresolved `Output`.
///
/// - **Upstream**: `alchemy/Output.evaluateAvailable`
pub fn[A, Req, R] Output::evaluate_available_json(
  self : Output[A, Req],
  upstream : Json,
) -> @Effect.Effect[Json?, AlchemyError, R] {
  let raw : @Effect.Effect[@ffi.Js, @Effect.RawError, R] = @Effect.unsafe_from_js(
    ffi_output_evaluate_available(@ffi.js(self), @ffi.ffi_json_to_js(upstream)),
  )
  decode_alchemy_error(raw).map(fn(res) {
    if ffi_is_output(res) {
      None
    } else {
      Some(@ffi.ffi_js_to_json(res))
    }
  })
}
