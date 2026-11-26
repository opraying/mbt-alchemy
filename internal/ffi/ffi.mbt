///|
/// Untyped JavaScript value. Never part of a public signature of the module.
#external
pub type Js

///|
pub fn[A] js(a : A) -> Js = "%identity"

///|
pub fn[A] Js::cast(v : Js) -> A = "%identity"

///|
pub extern "js" fn ffi_undefined() -> Js =
  #| () => undefined

///|
pub extern "js" fn ffi_null() -> Js =
  #| () => null

///|
pub extern "js" fn ffi_is_undefined(v : Js) -> Bool =
  #| (v) => v === undefined

///|
pub extern "js" fn ffi_is_nullish(v : Js) -> Bool =
  #| (v) => v == null

///|
pub extern "js" fn ffi_to_bool(v : Js) -> Bool =
  #| (v) => Boolean(v)

///|
pub extern "js" fn ffi_to_double(v : Js) -> Double =
  #| (v) => typeof v === "number" ? v : Number(v)

///|
pub extern "js" fn ffi_to_int32(v : Js) -> Int32 =
  #| (v) => v | 0

///|
pub extern "js" fn ffi_to_u32(v : Js) -> UInt32 =
  #| (v) => v | 0

///|
/// Normalize a MoonBit `Int64` to a signed 64-bit JS `BigInt`.
pub extern "js" fn ffi_i64_out(x : Int64) -> Js =
  #| (x) => BigInt.asIntN(64, x)

///|
/// Normalize a MoonBit `UInt` to an unsigned 32-bit JS number (`>>> 0`).
pub extern "js" fn ffi_u32_out(x : UInt32) -> Js =
  #| (x) => x >>> 0

///|
pub extern "js" fn ffi_same(a : Js, b : Js) -> Bool =
  #| (a, b) => a === b

///|
pub extern "js" fn ffi_to_string(v : Js) -> String =
  #| (v) => { try { return (v instanceof Error && v.stack) ? String(v.stack) : String(v); } catch { return "[js-opaque]"; } }

///|
pub extern "js" fn ffi_new_error(message : String) -> Js =
  #| (message) => new Error(message)

///|
pub extern "js" fn ffi_obj_new() -> Js =
  #| () => ({})

///|
pub extern "js" fn ffi_obj_set(obj : Js, key : String, value : Js) -> Unit =
  #| (obj, key, value) => {
  #|   if (key === "__proto__") {
  #|     Object.defineProperty(obj, key, { value, writable: true, enumerable: true, configurable: true });
  #|   } else {
  #|     obj[key] = value;
  #|   }
  #| }

///|
pub extern "js" fn ffi_raw_get(e : Js, key : String) -> Js =
  #| (e, key) => (e !== null && (typeof e === "object" || typeof e === "function") && key in e) ? e[key] : undefined

///|
pub extern "js" fn ffi_raw_cause(e : Js) -> Js =
  #| (e) => (e !== null && typeof e === "object" && e.cause != null) ? e.cause : undefined

///|
pub extern "js" fn ffi_get(value : Js, field : String) -> Js =
  #| (value, field) => value[field]

///|
pub extern "js" fn ffi_record_keys(obj : Js) -> FixedArray[String] =
  #| (obj) => obj && typeof obj === "object" ? Object.keys(obj) : []

///|
pub extern "js" fn ffi_record_get(obj : Js, key : String) -> Js =
  #| (obj, key) => obj[key]

///|
pub extern "js" fn ffi_record_from_entries(
  keys : FixedArray[String],
  values : FixedArray[Js],
) -> Js =
  #| (keys, values) => {
  #|   const o = {};
  #|   for (let i = 0; i < keys.length; i++) {
  #|     const k = keys[i];
  #|     if (k === "__proto__") {
  #|       Object.defineProperty(o, k, { value: values[i], writable: true, enumerable: true, configurable: true });
  #|     } else {
  #|       o[k] = values[i];
  #|     }
  #|   }
  #|   return o;
  #| }

///|
pub fn[V] ffi_map_to_record(m : Map[String, V], encode : (V) -> Js) -> Js {
  let obj = ffi_obj_new()
  m.each(fn(k, v) { ffi_obj_set(obj, k, encode(v)) })
  obj
}

///|
pub fn[V] ffi_record_to_map(obj : Js, decode : (Js) -> V) -> Map[String, V] {
  let out : Map[String, V] = Map([])
  for k in ffi_record_keys(obj) {
    out[k] = decode(ffi_record_get(obj, k))
  }
  out
}

///|
pub extern "js" fn ffi_js_value_kind(v : Js) -> String =
  #| (v) => {
  #|   if (v === null || v === undefined) return "null";
  #|   if (v === true) return "true";
  #|   if (v === false) return "false";
  #|   if (typeof v === "number") return Number.isFinite(v) ? "number" : "string";
  #|   if (typeof v === "string") return "string";
  #|   if (Array.isArray(v)) return "array";
  #|   if (typeof v === "object") return "object";
  #|   return "string";
  #| }

///|
pub fn ffi_json_to_js(j : Json) -> Js {
  match j {
    Null => ffi_null()
    True => js(true)
    False => js(false)
    Number(n, ..) => js(n)
    String(s) => js(s)
    Array(xs) => {
      let arr : FixedArray[Js] = FixedArray::makei(xs.length(), fn(i) {
        ffi_json_to_js(xs[i])
      })
      js(arr)
    }
    Object(m) => {
      let obj = ffi_obj_new()
      for k, v in m {
        ffi_obj_set(obj, k, ffi_json_to_js(v))
      }
      obj
    }
  }
}

///|
fn ffi_js_to_json_depth(v : Js, depth : Int32) -> Json {
  if depth <= 0 {
    return Json::string(ffi_to_string(v))
  }
  match ffi_js_value_kind(v) {
    "null" => Json::null()
    "true" => Json::boolean(true)
    "false" => Json::boolean(false)
    "number" => Json::number(v.cast())
    "string" => Json::string(ffi_to_string(v))
    "array" => {
      let raw : FixedArray[Js] = v.cast()
      let out : Array[Json] = Array::makei(raw.length(), fn(i) {
        ffi_js_to_json_depth(raw[i], depth - 1)
      })
      Json::array(out)
    }
    "object" => {
      let out : Map[String, Json] = Map([])
      for k in ffi_record_keys(v) {
        out[k] = ffi_js_to_json_depth(ffi_record_get(v, k), depth - 1)
      }
      Json::object(out)
    }
    _ => Json::string(ffi_to_string(v))
  }
}

///|
pub fn ffi_js_to_json(v : Js) -> Json {
  ffi_js_to_json_depth(v, 32)
}

///|
pub extern "js" fn ffi_pair(a : Js, b : Js) -> Js =
  #| (a, b) => [a, b]

///|
pub extern "js" fn ffi_tuple_at(tup : Js, idx : Int32) -> Js =
  #| (tup, idx) => tup[idx]

///|
pub extern "js" fn ffi_option_is_some(o : Js) -> Bool =
  #| (o) => o !== null && typeof o === "object" && o._tag === "Some"

///|
pub extern "js" fn ffi_option_value(o : Js) -> Js =
  #| (o) => o.value

///|
#module("effect/Option")
pub extern "js" fn ffi_option_none() -> Js = "none"

///|
#module("effect/Option")
pub extern "js" fn ffi_option_some(value : Js) -> Js = "some"

///|
pub extern "js" fn ffi_result_is_ok(r : Js) -> Bool =
  #| (r) => r !== null && typeof r === "object" && r._tag === "Success"

///|
pub extern "js" fn ffi_result_ok(r : Js) -> Js =
  #| (r) => r.success

///|
pub extern "js" fn ffi_result_err(r : Js) -> Js =
  #| (r) => r.failure

///|
#module("effect/Result")
pub extern "js" fn ffi_result_succeed(value : Js) -> Js = "succeed"

///|
#module("effect/Result")
pub extern "js" fn ffi_result_fail(error : Js) -> Js = "fail"

///|
#module("effect/DateTime")
pub extern "js" fn ffi_date_from_utc(dt : Js) -> Js = "toDateUtc"

///|
#module("effect/DateTime")
pub extern "js" fn ffi_utc_from_date(date : Js) -> Js = "fromDateUnsafe"

///|
pub extern "js" fn ffi_url_from_string(s : String) -> Js =
  #| (s) => new URL(s)

///|
pub extern "js" fn ffi_url_to_string(u : Js) -> String =
  #| (u) => typeof u === "string" ? u : u.href

///|
#module("effect/Context")
pub extern "js" fn ffi_service_key(id : String) -> Js = "Service"

///|
pub extern "js" fn ffi_service_key_cache(
  id : String,
  make : (String) -> Js,
) -> Js =
  #| (id, make) => {
  #|   const cache = (globalThis[Symbol.for("opraying/effect/keys")] ??= new Map());
  #|   let key = cache.get(id);
  #|   if (key === undefined) cache.set(id, key = make(id));
  #|   return key;
  #| }

///|
pub fn ffi_service_key_cached(id : String) -> Js {
  ffi_service_key_cache(id, ffi_service_key)
}

///|
#module("effect/Context")
pub extern "js" fn ffi_reference_key(id : String, options : Js) -> Js = "Reference"

///|
pub extern "js" fn ffi_reference_options(default_value : () -> Js) -> Js =
  #| (defaultValue) => ({ defaultValue })

///|
pub extern "js" fn ffi_reference_key_cache(
  id : String,
  default_value : () -> Js,
  make : (String, Js) -> Js,
  opts : (() -> Js) -> Js,
) -> Js =
  #| (id, defaultValue, make, opts) => {
  #|   const cache = (globalThis[Symbol.for("opraying/effect/refs")] ??= new Map());
  #|   let key = cache.get(id);
  #|   if (key === undefined) cache.set(id, key = make(id, opts(defaultValue)));
  #|   return key;
  #| }

///|
pub fn ffi_reference_key_cached(id : String, default_value : () -> Js) -> Js {
  ffi_reference_key_cache(
    id, default_value, ffi_reference_key, ffi_reference_options,
  )
}

///|
#module("effect/Effect")
pub extern "js" fn ffi_succeed(a : Js) -> Js = "succeed"

///|
#module("effect/Effect")
pub extern "js" fn ffi_fail(e : Js) -> Js = "fail"

///|
#module("effect/Effect")
pub extern "js" fn ffi_die(defect : Js) -> Js = "die"

///|
#module("effect/Effect")
pub extern "js" fn ffi_sync(f : () -> Js) -> Js = "sync"

///|
#module("effect/Effect")
pub extern "js" fn ffi_suspend(f : () -> Js) -> Js = "suspend"

///|
#module("effect/Effect")
pub extern "js" fn ffi_map(eff : Js, f : (Js) -> Js) -> Js = "map"

///|
#module("effect/Effect")
pub extern "js" fn ffi_flat_map(eff : Js, f : (Js) -> Js) -> Js = "flatMap"

///|
#module("effect/Effect")
pub extern "js" fn ffi_catch(eff : Js, f : (Js) -> Js) -> Js = "catch"

///|
#module("effect/Effect")
pub extern "js" fn ffi_map_error(eff : Js, f : (Js) -> Js) -> Js = "mapError"

///|
#module("effect/Effect")
pub extern "js" fn ffi_service(key : Js) -> Js = "service"

///|
#module("effect/Effect")
pub extern "js" fn ffi_provide_service(eff : Js, key : Js, value : Js) -> Js = "provideService"

///|
#module("effect/Effect")
pub extern "js" fn ffi_provide_layer(eff : Js, layer : Js) -> Js = "provide"

///|
#module("effect/Effect")
pub extern "js" fn ffi_promise(f : () -> Js) -> Js = "promise"

///|
#module("effect/Effect")
pub extern "js" fn ffi_run_promise_exit(eff : Js, options : Js) -> Js = "runPromiseExit"

///|
pub extern "js" fn ffi_signal_options(signal : Js) -> Js =
  #| (signal) => ({ signal })

///|
pub extern "js" fn ffi_then(
  p : Js,
  on_ok : (Js) -> Unit,
  on_err : (Js) -> Unit,
) -> Unit =
  #| (p, ok, err) => { p.then(ok, err) }

///|
#module("effect/Effect")
pub extern "js" fn ffi_effect_context() -> Js = "context"

///|
#module("effect/Context")
pub extern "js" fn ffi_context_get(ctx : Js, key : Js) -> Js = "get"

///|
#module("effect/Context")
pub extern "js" fn ffi_context_get_option(ctx : Js, key : Js) -> Js = "getOption"

///|
#module("effect/Layer")
pub extern "js" fn ffi_layer_succeed(key : Js, value : Js) -> Js = "succeed"

///|
#module("effect/Layer")
pub extern "js" fn ffi_layer_effect(key : Js, build : Js) -> Js = "effect"

///|
#module("effect/Layer")
pub extern "js" fn ffi_layer_provide(layer : Js, dep : Js) -> Js = "provide"

///|
#module("effect/Layer")
pub extern "js" fn ffi_layer_unwrap(effect : Js) -> Js = "unwrap"

///|
#module("effect/Layer")
pub extern "js" fn ffi_layer_catch(layer : Js, f : (Js) -> Js) -> Js = "catch"

///|
#module("effect/Layer")
pub extern "js" fn ffi_layer_merge2(a : Js, b : Js) -> Js = "mergeAll"

///|
#module("effect/Layer")
pub extern "js" fn ffi_layer_merge3(a : Js, b : Js, c : Js) -> Js = "mergeAll"

///|
#module("effect/Layer")
pub extern "js" fn ffi_layer_merge4(a : Js, b : Js, c : Js, d : Js) -> Js = "mergeAll"

///|
#module("effect/Layer")
pub extern "js" fn ffi_layer_merge5(
  a : Js,
  b : Js,
  c : Js,
  d : Js,
  e : Js,
) -> Js = "mergeAll"

///|
#module("effect/Stream")
pub extern "js" fn ffi_stream_unwrap(eff : Js) -> Js = "unwrap"

///|
#module("effect/Stream")
pub extern "js" fn ffi_stream_map_error(stream : Js, f : (Js) -> Js) -> Js = "mapError"

///|
#module("effect/Sink")
pub extern "js" fn ffi_sink_unwrap(eff : Js) -> Js = "unwrap"

///|
#module("effect/Sink")
pub extern "js" fn ffi_sink_map_error(sink : Js, f : (Js) -> Js) -> Js = "mapError"

///|
pub extern "js" fn ffi_is_mbt_error(e : Js) -> Bool =
  #| (e) => {
  #|   if (e === null || typeof e !== "object" || Object.hasOwn(e, "_tag")) return false;
  #|   const p = Object.getPrototypeOf(e);
  #|   return p !== null && Object.hasOwn(p, "$tag") && typeof p.$tag === "number";
  #| }

///|
pub extern "js" fn ffi_error_tag(e : Js) -> String? =
  #| (e) => (e !== null && typeof e === "object" && typeof e._tag === "string") ? e._tag : undefined

///|
pub extern "js" fn ffi_reason_tag(e : Js) -> String? =
  #| (e) => (e !== null && typeof e === "object" && e.reason !== null && typeof e.reason === "object" && typeof e.reason._tag === "string") ? e.reason._tag : undefined

///|
pub extern "js" fn ffi_error_message(e : Js) -> String =
  #| (e) => {
  #|   if (e !== null && typeof e === "object") {
  #|     if (typeof e.message === "string") return e.message;
  #|     try {
  #|       const s = JSON.stringify(e);
  #|       if (typeof s === "string") return s;
  #|     } catch {}
  #|   }
  #|   return String(e);
  #| }

///|
pub extern "js" fn ffi_typeof(v : Js) -> String =
  #| (v) => typeof v

///|
pub extern "js" fn ffi_is_array(v : Js) -> Bool =
  #| (v) => Array.isArray(v)

///|
pub extern "js" fn ffi_has_key(obj : Js, key : String) -> Bool =
  #| (obj, key) => obj !== null && (typeof obj === "object" || typeof obj === "function") && key in obj

///|
pub extern "js" fn ffi_array_length_raw(arr : Js) -> Js =
  #| (arr) => Array.isArray(arr) ? arr.length : 0

///|
pub fn ffi_array_len(arr : Js) -> Int32 {
  ffi_to_int32(ffi_array_length_raw(arr))
}

///|
pub extern "js" fn ffi_array_from_fixed(arr : FixedArray[Js]) -> Js =
  #| (arr) => Array.from(arr)

///|
pub extern "js" fn ffi_to_fixed_array(v : Js) -> FixedArray[Js] =
  #| (v) => Array.isArray(v) ? v : []

///|
pub extern "js" fn ffi_call0(f : Js) -> Js =
  #| (f) => f()

///|
pub extern "js" fn ffi_call1(f : Js, a : Js) -> Js =
  #| (f, a) => f(a)

///|
pub extern "js" fn ffi_call2(f : Js, a : Js, b : Js) -> Js =
  #| (f, a, b) => f(a, b)

///|
pub extern "js" fn ffi_call3(f : Js, a : Js, b : Js, c : Js) -> Js =
  #| (f, a, b, c) => f(a, b, c)

///|
pub extern "js" fn ffi_method0(obj : Js, name : String) -> Js =
  #| (obj, name) => obj[name]()

///|
pub extern "js" fn ffi_method1(obj : Js, name : String, a : Js) -> Js =
  #| (obj, name, a) => obj[name](a)

///|
pub extern "js" fn ffi_method2(obj : Js, name : String, a : Js, b : Js) -> Js =
  #| (obj, name, a, b) => obj[name](a, b)

///|
#module("effect/Effect")
pub extern "js" fn ffi_effect_scoped(eff : Js) -> Js = "scoped"

///|
#module("effect/Effect")
pub extern "js" fn ffi_effect_cached(eff : Js) -> Js = "cached"

///|
#module("effect/Effect")
pub extern "js" fn ffi_effect_provide_service_effect(
  eff : Js,
  key : Js,
  service_eff : Js,
) -> Js = "provideServiceEffect"

///|
#module("effect/Layer")
pub extern "js" fn ffi_layer_provide_merge(layer : Js, dep : Js) -> Js = "provideMerge"

///|
#module("effect/Layer")
pub extern "js" fn ffi_layer_fresh(layer : Js) -> Js = "fresh"

///|
#module("effect/Layer")
pub extern "js" fn ffi_layer_empty() -> Js = "empty"

///|
pub extern "js" fn ffi_reason_value(e : Js) -> Js =
  #| (e) => (e !== null && typeof e === "object" && e.reason !== undefined) ? e.reason : undefined

///|
pub extern "js" fn ffi_json_parse_safe(s : String) -> Js =
  #| (s) => JSON.parse(s)

///|
pub extern "js" fn ffi_json_stringify(v : Js) -> String =
  #| (v) => JSON.stringify(v) ?? "null"

///|
/// Lazily import/build an Effect value returned asynchronously inside a Promise thunk.
pub fn ffi_lazy_effect(thunk : () -> Js) -> Js {
  ffi_flat_map(ffi_promise(thunk), fn(inner) { inner })
}

///|
#module("effect/Effect")
extern "js" fn ffi_promise_raw_thunk(thunk : Js) -> Js = "promise"

///|
extern "js" fn ffi_identity_js(x : Js) -> Js =
  #| (x) => x

///|
extern "js" fn ffi_promise_thunk_resource_create(
  loader : Js,
  export_name : String,
  id : String,
  props : Js,
) -> Js =
  #| (loader, exportName, id, props) => () =>
  #|   loader().then((m) => {
  #|     const target = m[exportName];
  #|     return props === undefined ? target(id) : target(id, props);
  #|   })

///|
extern "js" fn ffi_promise_thunk_resource_ref(
  loader : Js,
  export_name : String,
  id : String,
  has_stack : Bool,
  stack : String,
  has_stage : Bool,
  stage : String,
) -> Js =
  #| (loader, exportName, id, hasStack, stack, hasStage, stage) => () =>
  #|   loader().then((m) => {
  #|     const target = m[exportName];
  #|     if (!hasStack && !hasStage) return target.ref(id);
  #|     const opts = {};
  #|     if (hasStack) opts.stack = stack;
  #|     if (hasStage) opts.stage = stage;
  #|     return target.ref(id, opts);
  #|   })

///|
extern "js" fn ffi_promise_thunk_binding_call(
  loader : Js,
  export_name : String,
  resource : Js,
  has_data : Bool,
  data : Js,
) -> Js =
  #| (loader, exportName, resource, hasData, data) => () =>
  #|   loader().then((m) => {
  #|     const target = m[exportName];
  #|     return hasData ? target(resource, data) : target(resource);
  #|   })

///|
extern "js" fn ffi_promise_thunk_const_get(
  loader : Js,
  export_name : String,
  wrap_succeed : (Js) -> Js,
) -> Js =
  #| (loader, exportName, wrapSucceed) => () =>
  #|   loader().then((m) => wrapSucceed(m[exportName]))

///|
/// Lazily import a module and invoke a ResourceClass constructor returning an Effect.
pub fn ffi_lazy_resource_create(
  loader : Js,
  export_name : String,
  id : String,
  props : Js,
) -> Js {
  let thunk = ffi_promise_thunk_resource_create(loader, export_name, id, props)
  ffi_flat_map(ffi_promise_raw_thunk(thunk), ffi_identity_js)
}

///|
/// Lazily import a module and invoke `ResourceClass.ref(id, opts)` returning an Effect.
pub fn ffi_lazy_resource_ref(
  loader : Js,
  export_name : String,
  id : String,
  stack : String?,
  stage : String?,
) -> Js {
  let (has_stack, s_val) = match stack {
    Some(s) => (true, s)
    None => (false, "")
  }
  let (has_stage, st_val) = match stage {
    Some(s) => (true, s)
    None => (false, "")
  }
  let thunk = ffi_promise_thunk_resource_ref(
    loader, export_name, id, has_stack, s_val, has_stage, st_val,
  )
  ffi_flat_map(ffi_promise_raw_thunk(thunk), ffi_identity_js)
}

///|
/// Lazily import a module and invoke a `Binding.Service(resource, data?)` returning an Effect.
pub fn ffi_lazy_binding_call(
  loader : Js,
  export_name : String,
  resource : Js,
  data : Json?,
) -> Js {
  let (has_data, d_js) = match data {
    Some(j) => (true, ffi_json_to_js(j))
    None => (false, ffi_undefined())
  }
  let thunk = ffi_promise_thunk_binding_call(
    loader, export_name, resource, has_data, d_js,
  )
  ffi_flat_map(ffi_promise_raw_thunk(thunk), ffi_identity_js)
}

///|
/// Lazily import a module and resolve a Layer constant via `() -> Promise<Layer>`.
pub extern "js" fn ffi_lazy_layer_const_promise(
  loader : Js,
  export_name : String,
) -> () -> Js =
  #| (loader, exportName) => () => loader().then((m) => m[exportName])

///|
/// Lazily import a module and invoke a Layer-returning function via `() -> Promise<Layer>`.
pub extern "js" fn ffi_lazy_layer_call_promise(
  loader : Js,
  export_name : String,
  args : FixedArray[Js],
  has_args : Bool,
) -> () -> Js =
  #| (loader, exportName, args, hasArgs) => () => loader().then((m) => hasArgs ? m[exportName](...args) : m[exportName]())

///|
/// Lazily import a module and call a synchronous, Promise-returning, or Effect-returning export.
/// `ret_kind`: `0` = Effect, `1` = Promise, `2` = Sync value.
///
/// Only the module load runs inside `Effect.promise` (a failed `import()` is a defect: the
/// package is missing or broken). The call itself runs under `Effect.try` / `Effect.tryPromise`,
/// so a synchronous throw or a rejected Promise lands in the typed failure channel, where
/// generated wrappers decode it into `@Alchemy.AlchemyError` instead of dying.
pub fn ffi_lazy_fn_call(
  loader : Js,
  export_name : String,
  args : FixedArray[Js],
  has_args : Bool,
  ret_kind : Int32,
) -> Js {
  ffi_flat_map(ffi_promise_raw_thunk(loader), fn(m) {
    let call = ffi_bind_export_call(m, export_name, args, has_args)
    match ret_kind {
      0 => ffi_flat_map(ffi_try_sync(ffi_try_options(call)), ffi_identity_js)
      1 => ffi_try_promise(ffi_try_options(call))
      _ => ffi_try_sync(ffi_try_options(call))
    }
  })
}

///|
/// `() => m[exportName](...args)`, the deferred call of a loaded module export.
extern "js" fn ffi_bind_export_call(
  m : Js,
  export_name : String,
  args : FixedArray[Js],
  has_args : Bool,
) -> Js =
  #| (m, exportName, args, hasArgs) => () => (hasArgs ? m[exportName](...args) : m[exportName]())

///|
/// `{ try, catch }` options that keep the thrown/rejected value as the raw failure.
extern "js" fn ffi_try_options(thunk : Js) -> Js =
  #| (thunk) => ({ try: thunk, catch: (e) => e })

///|
#module("effect/Effect")
extern "js" fn ffi_try_sync(options : Js) -> Js = "try"

///|
#module("effect/Effect")
extern "js" fn ffi_try_promise(options : Js) -> Js = "tryPromise"

///|
/// Lazily import a module and read a value/config/reference export as an Effect.
pub fn ffi_lazy_const_get(loader : Js, export_name : String) -> Js {
  let thunk = ffi_promise_thunk_const_get(loader, export_name, ffi_succeed)
  ffi_flat_map(ffi_promise_raw_thunk(thunk), ffi_identity_js)
}

///|
/// Convert a MoonBit string sequence (an `Array[String]` coerces) to a native JS string array.
pub fn ffi_str_array_to_js(arr : ArrayView[String]) -> Js {
  ffi_array_from_fixed(FixedArray::makei(arr.length(), fn(i) { js(arr[i]) }))
}

///|
/// Convert a MoonBit `Map[String, String]` to a native JS plain record object.
pub fn ffi_str_map_to_js(m : Map[String, String]) -> Js {
  let obj = ffi_obj_new()
  for k, v in m {
    ffi_obj_set(obj, k, js(v))
  }
  obj
}

///|
/// Merge a MoonBit `Json` object's properties onto an existing mutable JS props object.
pub fn ffi_obj_merge_json(target : Js, extra : Json) -> Unit {
  ffi_obj_merge_raw(target, ffi_json_to_js(extra))
}

///|
extern "js" fn ffi_obj_merge_raw(target : Js, src : Js) -> Unit =
  #| (target, src) => {
  #|   if (src && typeof src === "object" && !Array.isArray(src)) {
  #|     Object.assign(target, src);
  #|   }
  #| }

///|
/// Decode a JS `string[]` (or `null`/`undefined` -> empty) into a MoonBit `Array[String]`
/// (a MoonBit `Array` is a `{ buf, len }` object, not a JS array).
pub fn ffi_js_to_str_array(v : Js) -> Array[String] {
  let raw = ffi_to_fixed_array(v)
  Array::makei(raw.length(), fn(i) { ffi_to_string(raw[i]) })
}

///|
/// Decode `null`/`undefined` -> `None`, else `Some(String(v))`.
pub fn ffi_to_opt_string(v : Js) -> String? {
  if ffi_is_nullish(v) {
    None
  } else {
    Some(ffi_to_string(v))
  }
}

///|
/// Decode `null`/`undefined` -> `None`, else `Some(Number(v))`.
pub fn ffi_to_opt_double(v : Js) -> Double? {
  if ffi_is_nullish(v) {
    None
  } else {
    Some(ffi_to_double(v))
  }
}

///|
/// Decode `null`/`undefined` -> `None`, else `Some(Boolean(v))`.
pub fn ffi_to_opt_bool(v : Js) -> Bool? {
  if ffi_is_nullish(v) {
    None
  } else {
    Some(ffi_to_bool(v))
  }
}

///|
/// Decode a JS `Record<string, string>` into a MoonBit `Map[String, String]`.
pub fn ffi_to_str_map(v : Js) -> Map[String, String] {
  ffi_record_to_map(v, ffi_to_string)
}

///|
/// Discard a JS value (`void` results).
pub fn ffi_to_unit(_v : Js) -> Unit {

}
