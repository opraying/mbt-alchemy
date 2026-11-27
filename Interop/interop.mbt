/// - **Overlay**: Alchemy JavaScript/TypeScript edge built directly over `opraying/effect/Interop`.

///|
pub type ErrorTag = @effect_interop.ErrorTag

///|
pub type Tagged[E] = @effect_interop.Tagged[E]

///|
pub type TaggedPlain[E] = @effect_interop.TaggedPlain[E]

///|
pub type JsError = @effect_interop.JsError

///|
/// Construct an `ErrorTag` mapping a MoonBit `suberror` constructor to its JS `_tag` and fields.
///
/// - **Extension**: MoonBit idiomatic API helper in `opraying/alchemy/Interop`.
pub fn error_tag(tag : String, fields~ : ArrayView[String] = []) -> ErrorTag {
  @effect_interop.ErrorTag::new(tag, fields=fields.to_owned())
}

///|
/// Decorate typed failures with `_tag` and field getters so TypeScript callers can match them.
///
/// - **Extension**: MoonBit JS FFI error bridge in `opraying/alchemy/Interop`.
pub fn[A, E : @effect_interop.TaggedError, R] tagged(
  effect : @Effect.Effect[A, E, R],
) -> @Effect.Effect[A, Tagged[E], R] {
  @effect_interop.tagged(effect)
}

///|
/// Produce plain `{ _tag, ...fields }` failure objects for serialization across JS boundaries.
///
/// - **Extension**: MoonBit JS FFI error bridge in `opraying/alchemy/Interop`.
pub fn[A, E : @effect_interop.TaggedError, R] tagged_plain(
  effect : @Effect.Effect[A, E, R],
) -> @Effect.Effect[A, TaggedPlain[E], R] {
  @effect_interop.tagged_plain(effect)
}

///|
/// Recover the underlying MoonBit error type `E` from `Tagged[E]`.
///
/// - **Extension**: MoonBit JS FFI error bridge in `opraying/alchemy/Interop`.
pub fn[A, E, R] untag(
  effect : @Effect.Effect[A, Tagged[E], R],
) -> @Effect.Effect[A, E, R] {
  @effect_interop.untag(effect)
}

///|
/// View an `@Effect.RawError` as a `JsError`.
///
/// - **Extension**: MoonBit JS FFI error bridge in `opraying/alchemy/Interop`.
pub fn js_error_from_raw(raw : @Effect.RawError) -> JsError {
  @effect_interop.JsError::from_raw(raw)
}

///|
/// Convert a MoonBit `Json` value into a plain JavaScript value (`#external` wrapper erased).
///
/// - **Extension**: MoonBit JSON-to-JS conversion helper in `opraying/alchemy/Interop`.
pub fn[T] from_json(value : Json) -> T {
  @ffi.ffi_json_to_js(value).cast()
}

///|
/// Convert any JavaScript value into a bounded MoonBit `Json` value.
///
/// - **Extension**: MoonBit JS-to-JSON conversion helper in `opraying/alchemy/Interop`.
pub fn[T] to_json(value : T) -> Json {
  @ffi.ffi_js_to_json(@ffi.js(value))
}

///|
/// View any MoonBit/JS value at the typed TypeScript boundary without copying.
///
/// - **Extension**: MoonBit JS FFI zero-copy cast helper in `opraying/alchemy/Interop`.
pub fn[From, To] unsafe_cast(value : From) -> To {
  @ffi.js(value).cast()
}

///|
#module("alchemy/Resource")
extern "js" fn ffi_is_resource(v : @ffi.Js) -> Bool = "isResource"

///|
#module("alchemy/Output")
extern "js" fn ffi_is_output(v : @ffi.Js) -> Bool = "isOutput"

///|
#module("alchemy/Action")
extern "js" fn ffi_is_action(v : @ffi.Js) -> Bool = "isAction"

///|
/// Return `true` when the runtime value is an Alchemy `Resource`.
///
/// - **Upstream**: `alchemy/Resource.isResource`
pub fn[T] is_resource(value : T) -> Bool {
  ffi_is_resource(@ffi.js(value))
}

///|
/// Return `true` when the runtime value is an Alchemy `Output`.
///
/// - **Upstream**: `alchemy/Output.isOutput`
pub fn[T] is_output(value : T) -> Bool {
  ffi_is_output(@ffi.js(value))
}

///|
/// Return `true` when the runtime value is an Alchemy `Action`.
///
/// - **Upstream**: `alchemy/Action.isAction`
pub fn[T] is_action(value : T) -> Bool {
  ffi_is_action(@ffi.js(value))
}

///|
/// Re-export `opraying/effect/Interop.decode_error` for Alchemy TypeScript errors.
///
/// - **Extension**: MoonBit JS FFI error bridge in `opraying/alchemy/Interop`.
pub fn[A, E, R] decode_error(
  effect : @Effect.Effect[A, JsError, R],
  decode : (JsError) -> E?,
) -> @Effect.Effect[A, E, R] {
  @effect_interop.decode_error(effect, decode)
}
