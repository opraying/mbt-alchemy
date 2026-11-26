// Runtime tests for the lazy `import()` call bridge used by every generated function.

///|
/// A stand-in for `() => () => import("<spec>")`: a module with Promise-returning, throwing,
/// and synchronous exports.
extern "js" fn fake_module_loader() -> @ffi.Js =
  #| () => () => Promise.resolve({
  #|   ok: (x) => Promise.resolve(x + 1),
  #|   rejects: () => Promise.reject(Object.assign(new Error("api down"), { _tag: "ApiUnavailable" })),
  #|   throws: () => { throw new Error("bad input") },
  #|   plain: (a, b) => a * b,
  #| })

///|
fn lazy_call(
  name : String,
  args : FixedArray[@ffi.Js],
  ret_kind : Int,
) -> @Effect.Effect[Json, @Alchemy.AlchemyError, @Effect.NoEnv] {
  let raw : @Effect.Effect[@ffi.Js, @Effect.RawError, @Effect.NoEnv] = @Effect.unsafe_from_js(
    @ffi.ffi_lazy_fn_call(
      fake_module_loader(),
      name,
      args,
      args.length() > 0,
      ret_kind,
    ),
  )
  @Alchemy.decode_alchemy_error(raw).map(@ffi.ffi_js_to_json)
}

///|
async test "lazy fn call: Promise and sync results succeed" {
  assert_eq(@Async.wait(lazy_call("ok", [@ffi.js(41.0)], 1)), Json::number(42.0))
  assert_eq(
    @Async.wait(lazy_call("plain", [@ffi.js(6.0), @ffi.js(7.0)], 2)),
    Json::number(42.0),
  )
}

///|
async test "lazy fn call: rejected Promise is a typed AlchemyError, not a defect" {
  let res = try {
    @Async.wait(lazy_call("rejects", [], 1)) |> Ok
  } catch {
    e => Err(e)
  }
  guard res is Err(err) else { fail("expected a failure, got a success") }
  guard err is @Alchemy.AlchemyError::RawAlchemyError(tag~, message~, ..) else {
    fail("expected AlchemyError::RawAlchemyError, got \{err}")
  }
  assert_eq(tag, "ApiUnavailable")
  assert_eq(message, "api down")
}

///|
async test "lazy fn call: synchronous throw is a typed AlchemyError" {
  let res = try {
    @Async.wait(lazy_call("throws", [], 2)) |> Ok
  } catch {
    e => Err(e)
  }
  guard res is Err(err) else { fail("expected a failure, got a success") }
  guard err is @Alchemy.AlchemyError::RawAlchemyError(message~, ..) else {
    fail("expected AlchemyError::RawAlchemyError, got \{err}")
  }
  assert_eq(message, "bad input")
}
