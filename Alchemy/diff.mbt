/// - **Overlay**: Typed plan-time Diff actions and resolution helpers over `alchemy/Diff`.

///|
/// Outcome of comparing persisted resource state with desired props (`Noop`, `Update`, or `Replace`).
#derive(Eq, @debug.Debug)
pub(all) enum DiffAction {
  Noop(stables~ : Array[String])
  Update(stables~ : Array[String])
  Replace(delete_first~ : Bool)
}

///|
pub extend DiffAction with Eq::{equal, not_equal}

///|
pub extend DiffAction with @debug.Debug::{to_repr}

///|
pub impl Show for DiffAction with fn output(self, logger) {
  match self {
    Noop(stables~) => {
      logger.write_string("Noop(")
      logger.write_string(stables.length().to_string())
      logger.write_string(" stables)")
    }
    Update(stables~) => {
      logger.write_string("Update(")
      logger.write_string(stables.length().to_string())
      logger.write_string(" stables)")
    }
    Replace(delete_first~) => {
      logger.write_string("Replace(delete_first=")
      logger.write_string(delete_first.to_string())
      logger.write_string(")")
    }
  }
}

///|
pub extend DiffAction with Show::{to_string, output}

///|
extern "js" fn ffi_diff_noop(stables : FixedArray[String]) -> @ffi.Js =
  #| (stables) => ({ action: "noop", stables })

///|
extern "js" fn ffi_diff_update(stables : FixedArray[String]) -> @ffi.Js =
  #| (stables) => ({ action: "update", stables })

///|
extern "js" fn ffi_diff_replace(delete_first : Bool) -> @ffi.Js =
  #| (deleteFirst) => ({ action: "replace", deleteFirst })

///|
/// Convert a MoonBit `DiffAction` into an Alchemy JS `Diff` object.
///
/// - **Upstream**: `alchemy/Diff.Diff`
pub fn DiffAction::to_json(self : DiffAction) -> Json {
  match self {
    Noop(stables~) =>
      Json::object({
        "action": Json::string("noop"),
        "stables": Json::array(stables.map(fn(s) { Json::string(s) })),
      })
    Update(stables~) =>
      Json::object({
        "action": Json::string("update"),
        "stables": Json::array(stables.map(fn(s) { Json::string(s) })),
      })
    Replace(delete_first~) =>
      Json::object({
        "action": Json::string("replace"),
        "deleteFirst": Json::boolean(delete_first),
      })
  }
}

///|
fn diff_to_js_raw(diff : DiffAction) -> @ffi.Js {
  match diff {
    Noop(stables~) => ffi_diff_noop(FixedArray::from_array(stables))
    Update(stables~) => ffi_diff_update(FixedArray::from_array(stables))
    Replace(delete_first~) => ffi_diff_replace(delete_first)
  }
}

///|
/// Parse an optional JS diff result into `DiffAction?`.
///
/// - **Upstream**: `alchemy/Diff.Diff`
pub fn DiffAction::from_json(raw : Json) -> DiffAction? {
  match raw {
    Object(map) =>
      match map.get("action") {
        Some(String("noop")) => {
          let stables = match map.get("stables") {
            Some(Array(xs)) =>
              xs.filter_map(fn(x) {
                match x {
                  String(s) => Some(s)
                  _ => None
                }
              })
            _ => []
          }
          Some(Noop(stables~))
        }
        Some(String("update")) => {
          let stables = match map.get("stables") {
            Some(Array(xs)) =>
              xs.filter_map(fn(x) {
                match x {
                  String(s) => Some(s)
                  _ => None
                }
              })
            _ => []
          }
          Some(Update(stables~))
        }
        Some(String("replace")) => {
          let df = match map.get("deleteFirst") {
            Some(True) => true
            _ => false
          }
          Some(Replace(delete_first=df))
        }
        _ => None
      }
    _ => None
  }
}

///|
#module("alchemy/Diff")
extern "js" fn ffi_is_resolved(v : @ffi.Js) -> Bool = "isResolved"

///|
#module("alchemy/Diff")
extern "js" fn ffi_has_unresolved(v : @ffi.Js) -> Bool = "hasUnresolvedInputs"

///|
#module("alchemy/Diff")
extern "js" fn ffi_strip_unresolved(v : @ffi.Js) -> @ffi.Js = "stripUnresolved"

///|
#module("alchemy/Diff")
extern "js" fn ffi_strip_effects(v : @ffi.Js) -> @ffi.Js = "stripEffects"

///|
#module("alchemy/Diff")
extern "js" fn ffi_have_props_changed(olds : @ffi.Js, news : @ffi.Js) -> Bool = "havePropsChanged"

///|
#module("alchemy/Diff")
extern "js" fn ffi_some_props_diff(
  olds : @ffi.Js,
  news : @ffi.Js,
  keys : FixedArray[String],
) -> Bool = "somePropsAreDifferent"

///|
#module("alchemy/Diff")
extern "js" fn ffi_any_props_diff(
  olds : @ffi.Js,
  news : @ffi.Js,
  keys : FixedArray[String],
) -> Bool = "anyPropsAreDifferent"

///|
#module("alchemy/Diff")
extern "js" fn ffi_deep_equal(a : @ffi.Js, b : @ffi.Js) -> Bool = "deepEqual"

///|
/// Return `true` when `value` contains no unresolved `Output` or `Effect` expressions.
///
/// - **Upstream**: `alchemy/Diff.isResolved`
pub fn[T] is_resolved(value : T) -> Bool {
  ffi_is_resolved(@ffi.js(value))
}

///|
/// Return `true` when `value` still holds any unresolved `Output` or `Effect` expression.
///
/// - **Upstream**: `alchemy/Diff.hasUnresolvedInputs`
pub fn[T] has_unresolved_inputs(value : T) -> Bool {
  ffi_has_unresolved(@ffi.js(value))
}

///|
/// Deeply replace unresolved `Output`/`Effect` nodes with `undefined` prior to persisting state.
///
/// - **Upstream**: `alchemy/Diff.stripUnresolved`
pub fn[T] strip_unresolved(value : T) -> T {
  ffi_strip_unresolved(@ffi.js(value)).cast()
}

///|
/// Deeply strip `Effect` values from a props/state object.
///
/// - **Upstream**: `alchemy/Diff.stripEffects`
pub fn[T] strip_effects(value : T) -> T {
  ffi_strip_effects(@ffi.js(value)).cast()
}

///|
/// Return `true` if resolved `news` differs from `olds`.
///
/// - **Upstream**: `alchemy/Diff.havePropsChanged`
pub fn[P] have_props_changed(olds : P?, news : P) -> Bool {
  let old_js = match olds {
    Some(o) => @ffi.js(o)
    None => @ffi.ffi_undefined()
  }
  ffi_have_props_changed(old_js, @ffi.js(news))
}

///|
/// Return `true` if any of the named `keys` changed between `olds` and `news`.
///
/// - **Upstream**: `alchemy/Diff.somePropsAreDifferent`
pub fn[P] some_props_are_different(
  olds : P,
  news : P,
  keys : ArrayView[String],
) -> Bool {
  ffi_some_props_diff(
    @ffi.js(olds),
    @ffi.js(news),
    FixedArray::from_iter(keys.iter()),
  )
}

///|
/// Return `true` if any key except those excluded differs between `olds` and `news`.
///
/// - **Upstream**: `alchemy/Diff.anyPropsAreDifferent`
pub fn[P] any_props_are_different(
  olds : P,
  news : P,
  keys : ArrayView[String],
) -> Bool {
  ffi_any_props_diff(
    @ffi.js(olds),
    @ffi.js(news),
    FixedArray::from_iter(keys.iter()),
  )
}

///|
/// Structural equality check matching Alchemy's diff engine (`alchemy/Diff.deepEqual`).
///
/// - **Upstream**: `alchemy/Diff.deepEqual`
pub fn[A, B] deep_equal(a : A, b : B) -> Bool {
  ffi_deep_equal(@ffi.js(a), @ffi.js(b))
}

///|
/// Structural equality check converting MoonBit `Json` values to plain JS data first.
///
/// - **Extension**: MoonBit JSON equality helper over `alchemy/Diff.deepEqual`.
pub fn deep_equal_json(a : Json, b : Json) -> Bool {
  ffi_deep_equal(@ffi.ffi_json_to_js(a), @ffi.ffi_json_to_js(b))
}

///|
/// Structural equality check for MoonBit `Json` values with optional `strip_nullish` normalization.
///
/// - **Upstream**: `alchemy/Diff.deepEqual`
pub fn deep_equal_json_with(
  a : Json,
  b : Json,
  strip_nullish~ : Bool = false,
) -> Bool {
  ffi_deep_equal_with(
    @ffi.ffi_json_to_js(a),
    @ffi.ffi_json_to_js(b),
    ffi_deep_equal_opts(strip_nullish),
  )
}

///|
/// Deduplicate and sort a JSON array of binding objects (`{ sid, data }`) by `sid`.
///
/// - **Upstream**: `alchemy/Diff.dedupeBindings`
pub fn dedupe_bindings_json(bindings : Json) -> Json {
  @ffi.ffi_js_to_json(ffi_dedupe_bindings(@ffi.ffi_json_to_js(bindings)))
}

///|
/// Compute sorted binding actions (`create`, `update`, `delete`, `noop`) between two JSON binding arrays.
///
/// - **Upstream**: `alchemy/Diff.diffBindings`
pub fn diff_bindings_json(old_bindings : Json, new_bindings : Json) -> Json {
  @ffi.ffi_js_to_json(
    ffi_diff_bindings(
      @ffi.ffi_json_to_js(old_bindings),
      @ffi.ffi_json_to_js(new_bindings),
    ),
  )
}
