/// - **Overlay**: Typed error definitions and raw error decoders for Alchemy core runtime.

///|
/// Errors raised by Alchemy planning, resource policy checks, provider resolution, and apply execution.
#derive(Eq, @debug.Debug)
pub(all) suberror AlchemyError {
  OwnedBySomeoneElse(
    message~ : String,
    resource_type~ : String?,
    logical_id~ : String?,
    physical_name~ : String?,
  )
  UnverifiableReplacement(
    message~ : String,
    resource_type~ : String?,
    logical_id~ : String?,
  )
  ProtectedResource(
    message~ : String,
    resource_type~ : String?,
    logical_id~ : String?,
  )
  ConflictingProviderMode(message~ : String, fqn~ : String)
  MissingProvider(message~ : String, resource_type~ : String, fqn~ : String)
  MissingImplementation(
    message~ : String,
    resource_type~ : String,
    logical_id~ : String,
  )
  RefCycle(message~ : String, owner~ : String, target~ : String)
  DeclarationCycle(message~ : String, cycle~ : Array[String])
  InvalidSelection(message~ : String)
  RawAlchemyError(tag~ : String, reason~ : String?, message~ : String)
}

///|
pub extend AlchemyError with Eq::{equal, not_equal}

///|
pub extend AlchemyError with @debug.Debug::{to_repr}

///|
pub impl Show for AlchemyError with fn output(self, logger) {
  logger.write_string(self.message())
}

///|
pub extend AlchemyError with Show::{to_string, output}

///|
fn raw_opt_string(raw : @Effect.RawError, key : String) -> String? {
  match raw.get(key) {
    Some(String(s)) => Some(s)
    Some(Null) => None
    Some(other) => Some(other.stringify())
    None => None
  }
}

///|
fn raw_string_array(raw : @Effect.RawError, key : String) -> Array[String] {
  match raw.get(key) {
    Some(Array(xs)) =>
      xs.filter_map(fn(x) {
        match x {
          String(s) => Some(s)
          _ => None
        }
      })
    _ => []
  }
}

///|
/// Return the human-readable error message for any `AlchemyError` variant.
///
/// - **Extension**: MoonBit `suberror` accessor helper in `opraying/alchemy/Alchemy`.
pub fn AlchemyError::message(self : AlchemyError) -> String {
  match self {
    OwnedBySomeoneElse(message~, ..) => message
    UnverifiableReplacement(message~, ..) => message
    ProtectedResource(message~, ..) => message
    ConflictingProviderMode(message~, ..) => message
    MissingProvider(message~, ..) => message
    MissingImplementation(message~, ..) => message
    RefCycle(message~, ..) => message
    DeclarationCycle(message~, ..) => message
    InvalidSelection(message~) => message
    RawAlchemyError(message~, ..) => message
  }
}

///|
/// Return the upstream error `_tag` discriminator for matching error classes in generated packages.
///
/// - **Extension**: MoonBit error tag accessor in `opraying/alchemy/Alchemy`.
pub fn AlchemyError::tag(self : AlchemyError) -> String {
  match self {
    OwnedBySomeoneElse(..) => "OwnedBySomeoneElse"
    UnverifiableReplacement(..) => "UnverifiableReplacement"
    ProtectedResource(..) => "ProtectedResource"
    ConflictingProviderMode(..) => "ConflictingProviderModeError"
    MissingProvider(..) => "MissingProviderError"
    MissingImplementation(..) => "MissingImplementationError"
    RefCycle(..) => "RefCycleError"
    DeclarationCycle(..) => "DeclarationCycleError"
    InvalidSelection(..) => "InvalidResourceSelection"
    RawAlchemyError(tag~, ..) => tag
  }
}

///|
/// Decode a raw JavaScript/Effect error from Alchemy into a typed `AlchemyError`.
///
/// - **Extension**: MoonBit `suberror` raw error decoder in `opraying/alchemy/Alchemy`.
pub fn AlchemyError::from_raw(raw : @Effect.RawError) -> AlchemyError {
  let tag = raw.tag()
  let msg = raw.message()
  match tag {
    "OwnedBySomeoneElse" =>
      OwnedBySomeoneElse(
        message=msg,
        resource_type=raw_opt_string(raw, "resourceType"),
        logical_id=raw_opt_string(raw, "logicalId"),
        physical_name=raw_opt_string(raw, "physicalName"),
      )
    "UnverifiableReplacement" =>
      UnverifiableReplacement(
        message=msg,
        resource_type=raw_opt_string(raw, "resourceType"),
        logical_id=raw_opt_string(raw, "logicalId"),
      )
    "ProtectedResource" =>
      ProtectedResource(
        message=msg,
        resource_type=raw_opt_string(raw, "resourceType"),
        logical_id=raw_opt_string(raw, "logicalId"),
      )
    "ConflictingProviderModeError" =>
      ConflictingProviderMode(
        message=msg,
        fqn=raw_opt_string(raw, "fqn").unwrap_or(""),
      )
    "MissingProviderError" =>
      MissingProvider(
        message=msg,
        resource_type=raw_opt_string(raw, "resourceType").unwrap_or(""),
        fqn=raw_opt_string(raw, "fqn").unwrap_or(""),
      )
    "MissingImplementationError" =>
      MissingImplementation(
        message=msg,
        resource_type=raw_opt_string(raw, "resourceType").unwrap_or(""),
        logical_id=raw_opt_string(raw, "logicalId").unwrap_or(""),
      )
    "RefCycleError" =>
      RefCycle(
        message=msg,
        owner=raw_opt_string(raw, "owner").unwrap_or(""),
        target=raw_opt_string(raw, "target").unwrap_or(""),
      )
    "DeclarationCycleError" =>
      DeclarationCycle(message=msg, cycle=raw_string_array(raw, "cycle"))
    "InvalidResourceSelection" => InvalidSelection(message=msg)
    _ => RawAlchemyError(tag~, reason=raw.reason_tag(), message=msg)
  }
}

///|
/// Map raw JavaScript failures of an effect directly into `AlchemyError`.
///
/// - **Extension**: MoonBit JS FFI error bridge in `opraying/alchemy/Alchemy`.
pub fn[A, R] decode_alchemy_error(
  effect : @Effect.Effect[A, @Effect.RawError, R],
) -> @Effect.Effect[A, AlchemyError, R] {
  let eff : @Effect.Effect[A, AlchemyError, R] = @Effect.unsafe_from_js(effect)
  eff.decode_error_raw(fn(raw) { AlchemyError::from_raw(raw) })
}
