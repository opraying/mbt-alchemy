/// - **Overlay**: Typed `Input<T>` arguments (a plain value or a deploy-time `Output`) and boundary codecs between MoonBit and JavaScript representations.
///
/// Representation contract: an `Output[T, Req]` always resolves to the **MoonBit** representation
/// of `T`. For `String`, `Bool`, and `Double` that is the JavaScript value itself; `Json`,
/// `Array[String]`, `Map[String, String]`, and `Bool?`/`Double?` differ (a MoonBit `Array` is a
/// `{ buf, len }` object, `Json` is a tagged enum, `Bool?` uses a `-1` sentinel). Attribute getters
/// decode upstream values into that representation (`Resource::attr_*`), and `*Input` impls encode
/// back to the upstream representation when a value or `Output` is passed to a resource prop.

///|
/// The JavaScript value of an Alchemy `Input<T>`: a plain value or an `Output<T>` in the upstream
/// (JavaScript) representation, ready to be placed in a resource's props.
#external
pub type Input[T]

///|
fn[T] Input::raw(js : @ffi.Js) -> Input[T] {
  js.cast()
}

///|
/// Map an `Output` lazily into another representation (`Output.map`, evaluated at deploy time).
fn[T, Req] output_encode(
  out : Output[T, Req],
  encode : (@ffi.Js) -> @ffi.Js,
) -> @ffi.Js {
  ffi_output_map(@ffi.js(out), encode)
}

///|
/// A `String` prop argument: a literal or an `Output[String, _]` from another resource.
pub(open) trait StringInput {
  fn string_input(Self) -> Input[String]
}

///|
pub impl StringInput for String with fn string_input(self) {
  Input::raw(@ffi.js(self))
}

///|
pub impl[Req] StringInput for Output[String, Req] with fn string_input(self) {
  Input::raw(@ffi.js(self))
}

///|
/// A `Bool` prop argument: a literal or an `Output[Bool, _]`.
pub(open) trait BoolInput {
  fn bool_input(Self) -> Input[Bool]
}

///|
pub impl BoolInput for Bool with fn bool_input(self) {
  Input::raw(@ffi.js(self))
}

///|
pub impl[Req] BoolInput for Output[Bool, Req] with fn bool_input(self) {
  Input::raw(@ffi.js(self))
}

///|
/// A `number` prop argument: a `Double`, an `Int`, or an `Output[Double, _]`.
pub(open) trait NumberInput {
  fn number_input(Self) -> Input[Double]
}

///|
pub impl NumberInput for Double with fn number_input(self) {
  Input::raw(@ffi.js(self))
}

///|
pub impl NumberInput for Int32 with fn number_input(self) {
  Input::raw(@ffi.js(self.to_double()))
}

///|
pub impl[Req] NumberInput for Output[Double, Req] with fn number_input(self) {
  Input::raw(@ffi.js(self))
}

///|
/// A `string[]` prop argument: an `Array[String]` (array literals included), an
/// `ArrayView[String]` slice, or an `Output[Array[String], _]`.
pub(open) trait StringListInput {
  fn string_list_input(Self) -> Input[Array[String]]
}

///|
pub impl StringListInput for Array[String] with fn string_list_input(self) {
  Input::raw(@ffi.ffi_str_array_to_js(self[:]))
}

///|
pub impl StringListInput for ArrayView[String] with fn string_list_input(self) {
  Input::raw(@ffi.ffi_str_array_to_js(self))
}

///|
pub impl[Req] StringListInput for Output[Array[String], Req] with fn string_list_input(
  self,
) {
  Input::raw(
    output_encode(self, fn(v) {
      let arr : Array[String] = v.cast()
      @ffi.ffi_str_array_to_js(arr[:])
    }),
  )
}

///|
/// A `Record<string, string>` prop argument: a `Map[String, String]` or an
/// `Output[Map[String, String], _]`.
pub(open) trait StringMapInput {
  fn string_map_input(Self) -> Input[Map[String, String]]
}

///|
pub impl StringMapInput for Map[String, String] with fn string_map_input(self) {
  Input::raw(@ffi.ffi_str_map_to_js(self))
}

///|
pub impl[Req] StringMapInput for Output[Map[String, String], Req] with fn string_map_input(
  self,
) {
  Input::raw(
    output_encode(self, fn(v) {
      let m : Map[String, String] = v.cast()
      @ffi.ffi_str_map_to_js(m)
    }),
  )
}

///|
/// A structured prop argument (nested objects, unions, lists of objects): a `Json` value or an
/// `Output[Json, _]`.
pub(open) trait JsonInput {
  fn json_input(Self) -> Input[Json]
}

///|
pub impl JsonInput for Json with fn json_input(self) {
  Input::raw(@ffi.ffi_json_to_js(self))
}

///|
pub impl[Req] JsonInput for Output[Json, Req] with fn json_input(self) {
  Input::raw(
    output_encode(self, fn(v) {
      let j : Json = v.cast()
      @ffi.ffi_json_to_js(j)
    }),
  )
}

///|
/// Decode an upstream attribute with `decode`, keeping the result a lazy `Output`.
fn[A, T] Resource::attr_decoded(
  self : Resource[A],
  name : String,
  decode : (@ffi.Js) -> @ffi.Js,
) -> Output[T, @Effect.NoEnv] {
  ffi_output_map(@ffi.ffi_get(@ffi.js(self), name), decode).cast()
}

///|
/// An optional `string` attribute as `Output[String?, NoEnv]` (`null`/`undefined` -> `None`).
///
/// - **Extension**: MoonBit typed attribute decoder in `opraying/alchemy/Alchemy`.
pub fn[A] Resource::attr_opt_string(
  self : Resource[A],
  name : String,
) -> Output[String?, @Effect.NoEnv] {
  self.attr_decoded(name, fn(v) {
    let o : String? = if @ffi.ffi_is_nullish(v) {
      None
    } else {
      Some(@ffi.ffi_to_string(v))
    }
    @ffi.js(o)
  })
}

///|
/// An optional `boolean` attribute as `Output[Bool?, NoEnv]`.
///
/// - **Extension**: MoonBit typed attribute decoder in `opraying/alchemy/Alchemy`.
pub fn[A] Resource::attr_opt_bool(
  self : Resource[A],
  name : String,
) -> Output[Bool?, @Effect.NoEnv] {
  self.attr_decoded(name, fn(v) {
    let o : Bool? = if @ffi.ffi_is_nullish(v) {
      None
    } else {
      Some(@ffi.ffi_to_bool(v))
    }
    @ffi.js(o)
  })
}

///|
/// An optional `number` attribute as `Output[Double?, NoEnv]`.
///
/// - **Extension**: MoonBit typed attribute decoder in `opraying/alchemy/Alchemy`.
pub fn[A] Resource::attr_opt_double(
  self : Resource[A],
  name : String,
) -> Output[Double?, @Effect.NoEnv] {
  self.attr_decoded(name, fn(v) {
    let o : Double? = if @ffi.ffi_is_nullish(v) {
      None
    } else {
      Some(@ffi.ffi_to_double(v))
    }
    @ffi.js(o)
  })
}

///|
/// A structured attribute as `Output[Json, NoEnv]` holding a real MoonBit `Json` value
/// (pattern-matchable in `Output::map`); `undefined` decodes to `Json::null()`.
///
/// - **Extension**: MoonBit typed attribute decoder in `opraying/alchemy/Alchemy`.
pub fn[A] Resource::attr_json(
  self : Resource[A],
  name : String,
) -> Output[Json, @Effect.NoEnv] {
  self.attr_decoded(name, fn(v) { @ffi.js(@ffi.ffi_js_to_json(v)) })
}

///|
/// A `string[]` attribute as `Output[Array[String], NoEnv]` (missing -> empty array).
///
/// - **Extension**: MoonBit typed attribute decoder in `opraying/alchemy/Alchemy`.
pub fn[A] Resource::attr_string_list(
  self : Resource[A],
  name : String,
) -> Output[Array[String], @Effect.NoEnv] {
  self.attr_decoded(name, fn(v) { @ffi.js(@ffi.ffi_js_to_str_array(v)) })
}

///|
/// A `Record<string, string>` attribute as `Output[Map[String, String], NoEnv]`.
///
/// - **Extension**: MoonBit typed attribute decoder in `opraying/alchemy/Alchemy`.
pub fn[A] Resource::attr_string_map(
  self : Resource[A],
  name : String,
) -> Output[Map[String, String], @Effect.NoEnv] {
  self.attr_decoded(name, fn(v) {
    @ffi.js(@ffi.ffi_record_to_map(v, @ffi.ffi_to_string))
  })
}
