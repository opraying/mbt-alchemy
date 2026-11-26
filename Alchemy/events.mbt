/// - **Overlay**: Typed apply progress sessions and event streams over `alchemy/Report` and `alchemy/Events`.

///|
/// Progress session passed to provider lifecycle handlers (`session.note(...)`).
#external
pub type ScopedPlanStatusSession

///|
extern "js" fn ffi_make_noop_session(make_void : () -> @ffi.Js) -> @ffi.Js =
  #| (makeVoid) => ({ note: () => makeVoid() })

///|
/// Return a no-op status session for calling provider handlers outside `apply`.
///
/// - **Upstream**: `alchemy/Report.noopSession`
pub fn ScopedPlanStatusSession::noop() -> ScopedPlanStatusSession {
  ffi_make_noop_session(fn() { @ffi.ffi_succeed(@ffi.ffi_undefined()) }).cast()
}

///|
extern "js" fn ffi_note_opts(kind : String?) -> @ffi.Js =
  #| (kind) => (kind === undefined ? undefined : { kind })

///|
/// Record a status or output note for the current resource lifecycle step.
///
/// - **Upstream**: `alchemy/Report.ScopedPlanStatusSession.note`
pub fn[R] ScopedPlanStatusSession::note(
  self : ScopedPlanStatusSession,
  message : String,
  kind? : String,
) -> @Effect.Effect[Unit, @Effect.NoError, R] {
  @Effect.unsafe_from_js(
    @ffi.ffi_method2(
      @ffi.js(self),
      "note",
      @ffi.js(message),
      ffi_note_opts(kind),
    ),
  )
}

///|
/// Ambient CLI presentation service (`"CLI"`).
#external
pub type Cli

///|
pub impl @Effect.ServiceTag for Cli with fn service_id() {
  "CLI"
}

///|
pub extend Cli with @Effect.ServiceTag::{service_id}

///|
#module("alchemy/Events")
extern "js" fn ffi_emit(event : @ffi.Js) -> @ffi.Js = "emit"

///|
#module("alchemy/Events")
extern "js" fn ffi_is_known_event_type(tag : String) -> Bool = "isKnownEventType"

///|
/// Emit a structured Alchemy event JSON payload through the Effect logger.
///
/// - **Upstream**: `alchemy/Events.emit`
pub fn[R] emit_event(event : Json) -> @Effect.Effect[Unit, @Effect.NoError, R] {
  @Effect.unsafe_from_js(ffi_emit(@ffi.ffi_json_to_js(event)))
}

///|
/// Check whether `event_type` is one of the known engine event discriminators.
///
/// - **Upstream**: `alchemy/Events.isKnownEventType`
pub fn is_known_event_type(event_type : String) -> Bool {
  ffi_is_known_event_type(event_type)
}
