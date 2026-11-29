/// - **Overlay**: Plan, Apply, Deploy, Destroy, and Drift orchestration engine over `alchemy/{Plan,Apply,Deploy,Destroy,Drift}`.

///|
/// Errors raised by the Alchemy planning, deployment, destruction, or drift reconciliation engine.
#derive(Eq, @debug.Debug)
pub(all) suberror EngineError {
  DestroyError(message~ : String, failed_count~ : Int32, blocked_count~ : Int32)
  DriftResourceError(
    message~ : String,
    fqn~ : String,
    logical_id~ : String,
    resource_type~ : String,
    operation~ : String,
  )
  Alchemy(message~ : String, inner~ : @Alchemy.AlchemyError)
  StateStore(message~ : String, inner~ : @State.StateStoreError)
  Config(message~ : String)
  RawEngineError(tag~ : String, reason~ : String?, message~ : String)
}

///|
pub extend EngineError with Eq::{equal, not_equal}

///|
pub extend EngineError with @debug.Debug::{to_repr}

///|
pub impl Show for EngineError with fn output(self, logger) {
  logger.write_string(self.message())
}

///|
pub extend EngineError with Show::{to_string, output}

///|
/// Human-readable diagnostic message for an `EngineError`.
///
/// - **Extension**: MoonBit `suberror` accessor helper in `opraying/alchemy/Engine`.
pub fn EngineError::message(self : EngineError) -> String {
  match self {
    DestroyError(message~, ..) => message
    DriftResourceError(message~, ..) => message
    Alchemy(message~, ..) => message
    StateStore(message~, ..) => message
    Config(message~) => message
    RawEngineError(message~, ..) => message
  }
}

///|
fn raw_json_str(raw : @Effect.RawError, key : String) -> String {
  match raw.get(key) {
    Some(String(s)) => s
    Some(other) => other.stringify()
    None => ""
  }
}

///|
fn raw_json_arr_len(raw : @Effect.RawError, key : String) -> Int32 {
  match raw.get(key) {
    Some(Array(xs)) => xs.length()
    _ => 0
  }
}

///|
/// Decode any JavaScript engine failure into a typed `EngineError`.
///
/// - **Extension**: MoonBit raw error decoder in `opraying/alchemy/Engine`.
pub fn EngineError::from_raw(raw : @Effect.RawError) -> EngineError {
  let tag = raw.tag()
  let msg = raw.message()
  match tag {
    "DestroyError" => {
      let failures = raw_json_arr_len(raw, "failures")
      let blocked = raw_json_arr_len(raw, "blocked")
      DestroyError(message=msg, failed_count=failures, blocked_count=blocked)
    }
    "DriftResourceError" => {
      let fqn = raw_json_str(raw, "fqn")
      let logical_id = raw_json_str(raw, "logicalId")
      let resource_type = raw_json_str(raw, "resourceType")
      let operation = raw_json_str(raw, "operation")
      DriftResourceError(
        message=msg,
        fqn~,
        logical_id~,
        resource_type~,
        operation~,
      )
    }
    "StateStoreError" =>
      StateStore(message=msg, inner=@State.StateStoreError::from_raw(raw))
    "ConfigError" => Config(message=msg)
    "OwnedBySomeoneElse"
    | "UnverifiableReplacement"
    | "ProtectedResource"
    | "ConflictingProviderModeError"
    | "MissingProviderError"
    | "MissingImplementationError"
    | "RefCycleError"
    | "DeclarationCycleError"
    | "InvalidResourceSelection" =>
      Alchemy(message=msg, inner=@Alchemy.AlchemyError::from_raw(raw))
    _ => RawEngineError(tag~, reason=raw.reason_tag(), message=msg)
  }
}

///|
fn[A, R] wrap_engine(
  raw : @Effect.Effect[A, EngineError, R],
) -> @Effect.Effect[A, EngineError, R] {
  raw.decode_error_raw(fn(r) { EngineError::from_raw(r) })
}

///|
/// Computed execution plan produced by `Plan::make` or `plan_destroy`.
#external
pub type Plan[A]

///|
/// Serializable summary of one planned binding row.
#derive(Eq, @debug.Debug)
pub(all) struct PlannedBinding {
  sid : String
  action : String
}

///|
pub extend PlannedBinding with Eq::{equal, not_equal}

///|
pub extend PlannedBinding with @debug.Debug::{to_repr}

///|
/// Serializable summary of one planned resource row.
#derive(Eq, @debug.Debug)
pub(all) struct PlannedResource {
  fqn : String
  logical_id : String
  resource_type : String
  action : String
  bindings : Array[PlannedBinding]
  provider_mode : String?
}

///|
pub extend PlannedResource with Eq::{equal, not_equal}

///|
pub extend PlannedResource with @debug.Debug::{to_repr}

///|
/// Serializable summary of one planned action row.
#derive(Eq, @debug.Debug)
pub(all) struct PlannedAction {
  fqn : String
  logical_id : String
  action_type : String
  action : String
}

///|
pub extend PlannedAction with Eq::{equal, not_equal}

///|
pub extend PlannedAction with @debug.Debug::{to_repr}

///|
/// Structured description of a computed `Plan` (`resources` + `actions`).
#derive(Eq, @debug.Debug)
pub(all) struct PlanDescription {
  resources : Array[PlannedResource]
  actions : Array[PlannedAction]
}

///|
pub extend PlanDescription with Eq::{equal, not_equal}

///|
pub extend PlanDescription with @debug.Debug::{to_repr}

///|
#module("alchemy/Plan")
extern "js" fn ffi_plan_make(stack : @ffi.Js, opts : @ffi.Js) -> @ffi.Js = "make"

///|
#module("alchemy/Plan")
extern "js" fn ffi_plan_destroy(spec : @ffi.Js) -> @ffi.Js = "destroy"

///|
#module("alchemy/Plan")
extern "js" fn ffi_plan_describe(plan : @ffi.Js) -> @ffi.Js = "describePlan"

///|
#module("alchemy/Plan")
extern "js" fn ffi_plan_print(plan : @ffi.Js) -> String = "printPlan"

///|
#module("alchemy/Apply")
extern "js" fn ffi_apply(plan : @ffi.Js) -> @ffi.Js = "apply"

///|
#module("alchemy/Deploy")
extern "js" fn ffi_deploy(opts : @ffi.Js) -> @ffi.Js = "deploy"

///|
#module("alchemy/Destroy")
extern "js" fn ffi_destroy(opts : @ffi.Js) -> @ffi.Js = "destroy"

///|
#module("alchemy/Drift")
extern "js" fn ffi_drift_detect(stack : @ffi.Js) -> @ffi.Js = "detect"

///|
#module("alchemy/Drift")
extern "js" fn ffi_drift_repair(stack : @ffi.Js, opts : @ffi.Js) -> @ffi.Js = "repair"

///|
#module("alchemy/Drift")
extern "js" fn ffi_drift_plan(stack : @ffi.Js) -> @ffi.Js = "plan"

///|
extern "js" fn ffi_make_plan_opts(
  force : Bool,
  has_include : Bool,
  include_arr : FixedArray[String],
  has_exclude : Bool,
  exclude_arr : FixedArray[String],
) -> @ffi.Js =
  #| (force, hasInc, inc, hasExc, exc) => {
  #|   const o = {};
  #|   if (force) o.force = true;
  #|   if (hasInc) o.include = inc;
  #|   if (hasExc) o.exclude = exc;
  #|   return o;
  #| }

///|
extern "js" fn ffi_destroy_spec(name : String, stage : String) -> @ffi.Js =
  #| (name, stage) => ({ name, stage })

///|
extern "js" fn ffi_deploy_opts(
  stack : @ffi.Js,
  stage : String,
  dev : Bool,
  force : Bool,
  has_include : Bool,
  include_arr : FixedArray[String],
  has_exclude : Bool,
  exclude_arr : FixedArray[String],
) -> @ffi.Js =
  #| (stack, stage, dev, force, hasInc, inc, hasExc, exc) => {
  #|   const o = { stack, stage, dev };
  #|   if (force) o.force = true;
  #|   if (hasInc) o.include = inc;
  #|   if (hasExc) o.exclude = exc;
  #|   return o;
  #| }

///|
extern "js" fn ffi_destroy_opts(
  stack : @ffi.Js,
  stage : String,
  dev : Bool,
) -> @ffi.Js =
  #| (stack, stage, dev) => ({ stack, stage, dev })

///|
extern "js" fn ffi_drift_repair_opts(
  has_only : Bool,
  only : FixedArray[String],
) -> @ffi.Js =
  #| (hasOnly, only) => (hasOnly ? { only } : {})

///|
/// Compute a deployment `Plan[A]` by diffing a compiled `StackSpec` against the `State` store.
///
/// - **Upstream**: `alchemy/Plan.make`
pub fn[A, R] Plan::make(
  stack : @Alchemy.StackSpec,
  force~ : Bool = false,
  include_~ : ArrayView[String] = [],
  exclude~ : ArrayView[String] = [],
) -> @Effect.Effect[Plan[A], EngineError, R] {
  let opts = ffi_make_plan_opts(
    force,
    include_.length() > 0,
    FixedArray::from_iter(include_.iter()),
    exclude.length() > 0,
    FixedArray::from_iter(exclude.iter()),
  )
  wrap_engine(@Effect.unsafe_from_js(ffi_plan_make(@ffi.js(stack), opts)))
}

///|
/// Compute a full destruction `Plan[Unit]` for `(name, stage)` from persisted state alone.
///
/// - **Upstream**: `alchemy/Plan.destroy`
pub fn[R] plan_destroy(
  name : String,
  stage : String,
) -> @Effect.Effect[Plan[Unit], EngineError, R] {
  wrap_engine(
    @Effect.unsafe_from_js(ffi_plan_destroy(ffi_destroy_spec(name, stage))),
  )
}

///|
/// Extract serializable resource and action plan rows from a computed `Plan`.
///
/// - **Upstream**: `alchemy/Plan.describePlan`
pub fn[A] describe_plan(plan : Plan[A]) -> PlanDescription {
  let desc = ffi_plan_describe(@ffi.js(plan))
  let res_raw = @ffi.ffi_to_fixed_array(@ffi.ffi_get(desc, "resources"))
  let act_raw = @ffi.ffi_to_fixed_array(@ffi.ffi_get(desc, "actions"))
  let resources : Array[PlannedResource] = []
  for item in res_raw {
    let bind_raw = @ffi.ffi_to_fixed_array(@ffi.ffi_get(item, "bindings"))
    let bindings : Array[PlannedBinding] = []
    for b in bind_raw {
      bindings.push({
        sid: @ffi.ffi_to_string(@ffi.ffi_get(b, "sid")),
        action: @ffi.ffi_to_string(@ffi.ffi_get(b, "action")),
      })
    }
    let pm = @ffi.ffi_get(item, "providerMode")
    let provider_mode = if @ffi.ffi_is_nullish(pm) {
      None
    } else {
      Some(@ffi.ffi_to_string(pm))
    }
    resources.push({
      fqn: @ffi.ffi_to_string(@ffi.ffi_get(item, "fqn")),
      logical_id: @ffi.ffi_to_string(@ffi.ffi_get(item, "logicalId")),
      resource_type: @ffi.ffi_to_string(@ffi.ffi_get(item, "resourceType")),
      action: @ffi.ffi_to_string(@ffi.ffi_get(item, "action")),
      bindings,
      provider_mode,
    })
  }
  let actions : Array[PlannedAction] = []
  for item in act_raw {
    actions.push({
      fqn: @ffi.ffi_to_string(@ffi.ffi_get(item, "fqn")),
      logical_id: @ffi.ffi_to_string(@ffi.ffi_get(item, "logicalId")),
      action_type: @ffi.ffi_to_string(@ffi.ffi_get(item, "actionType")),
      action: @ffi.ffi_to_string(@ffi.ffi_get(item, "action")),
    })
  }
  { resources, actions, }
}

///|
/// Format a human-readable ASCII graph summary of a `Plan`.
///
/// - **Upstream**: `alchemy/Plan.printPlan`
pub fn[A] print_plan(plan : Plan[A]) -> String {
  ffi_plan_print(@ffi.js(plan))
}

///|
/// Execute a computed `Plan[A]` against cloud/local providers and return resolved outputs.
///
/// - **Upstream**: `alchemy/Apply.apply`
pub fn[A, R] apply(plan : Plan[A]) -> @Effect.Effect[A, EngineError, R] {
  wrap_engine(@Effect.unsafe_from_js(ffi_apply(@ffi.js(plan))))
}

///|
/// Evaluate, plan, render, and apply a `ConfiguredStack[A]` for `stage`.
///
/// - **Upstream**: `alchemy/Deploy.deploy`
pub fn[A, R] deploy(
  stack : @Alchemy.ConfiguredStack[A],
  stage~ : String = "dev",
  dev~ : Bool = false,
  force~ : Bool = false,
  include_~ : ArrayView[String] = [],
  exclude~ : ArrayView[String] = [],
) -> @Effect.Effect[A, EngineError, R] {
  let opts = ffi_deploy_opts(
    @ffi.js(stack),
    stage,
    dev,
    force,
    include_.length() > 0,
    FixedArray::from_iter(include_.iter()),
    exclude.length() > 0,
    FixedArray::from_iter(exclude.iter()),
  )
  wrap_engine(@Effect.unsafe_from_js(ffi_deploy(opts)))
}

///|
/// Plan and execute a full teardown (`Destroy.destroy`) of a `ConfiguredStack[A]` from persisted state.
///
/// - **Upstream**: `alchemy/Destroy.destroy`
pub fn[A, R] destroy(
  stack : @Alchemy.ConfiguredStack[A],
  stage~ : String = "dev",
  dev~ : Bool = false,
) -> @Effect.Effect[Unit, EngineError, R] {
  let opts = ffi_destroy_opts(@ffi.js(stack), stage, dev)
  wrap_engine(@Effect.unsafe_from_js(ffi_destroy(opts)))
}

///|
/// Per-resource drift detection result (`action`: `"unchanged" | "drifted" | "missing" | "skipped"`).
#derive(Eq, @debug.Debug)
pub(all) struct DriftResourceResult {
  fqn : String
  logical_id : String
  resource_type : String
  action : String
}

///|
pub extend DriftResourceResult with Eq::{equal, not_equal}

///|
pub extend DriftResourceResult with @debug.Debug::{to_repr}

///|
/// Parse a JS `DriftResult` object into MoonBit records keyed by FQN.
fn decode_drift_result(js_res : @ffi.Js) -> Map[String, DriftResourceResult] {
  let rec = @ffi.ffi_get(js_res, "resources")
  let out : Map[String, DriftResourceResult] = Map([])
  for fqn in @ffi.ffi_record_keys(rec) {
    let r = @ffi.ffi_record_get(rec, fqn)
    out[fqn] = {
      fqn,
      logical_id: @ffi.ffi_to_string(@ffi.ffi_get(r, "logicalId")),
      resource_type: @ffi.ffi_to_string(@ffi.ffi_get(r, "resourceType")),
      action: @ffi.ffi_to_string(@ffi.ffi_get(r, "action")),
    }
  }
  out
}

///|
/// Detect cloud state drift without mutating cloud resources or persisted state.
///
/// - **Upstream**: `alchemy/Drift.detect`
pub fn[R] drift_detect(
  name : String,
  stage : String,
) -> @Effect.Effect[Map[String, DriftResourceResult], EngineError, R] {
  wrap_engine(
    @Effect.unsafe_from_js(ffi_drift_detect(ffi_destroy_spec(name, stage))),
  ).map(decode_drift_result)
}

///|
/// Reconcile drifted or missing resources back to their last-deployed state.
///
/// - **Upstream**: `alchemy/Drift.repair`
pub fn[R] drift_repair(
  name : String,
  stage : String,
  only~ : ArrayView[String] = [],
) -> @Effect.Effect[Map[String, DriftResourceResult], EngineError, R] {
  let opts = ffi_drift_repair_opts(
    only.length() > 0,
    FixedArray::from_iter(only.iter()),
  )
  wrap_engine(
    @Effect.unsafe_from_js(
      ffi_drift_repair(ffi_destroy_spec(name, stage), opts),
    ),
  ).map(decode_drift_result)
}

///|
/// Detect drift and project the outcome onto a standard `Plan`.
///
/// - **Upstream**: `alchemy/Drift.plan`
pub fn[R] drift_plan(
  name : String,
  stage : String,
) -> @Effect.Effect[
  (Map[String, DriftResourceResult], Plan[Unit]),
  EngineError,
  R,
] {
  wrap_engine(
    @Effect.unsafe_from_js(ffi_drift_plan(ffi_destroy_spec(name, stage))),
  ).map(fn(raw : @ffi.Js) {
    let res = decode_drift_result(@ffi.ffi_get(raw, "result"))
    let p : Plan[Unit] = @ffi.ffi_get(raw, "plan").cast()
    (res, p)
  })
}

///|
/// Execution phase resolved by Alchemy (`"plan"` or `"runtime"`).
///
/// - **Upstream**: `alchemy/Phase.ALCHEMY_PHASE`
#derive(Eq, Debug)
pub(all) enum AlchemyPhase {
  Plan
  Runtime
}

///|
/// Wire string representation (`"plan"` / `"runtime"`) for `AlchemyPhase`.
///
/// - **Extension**: MoonBit wire-format projection for `AlchemyPhase`.
pub fn AlchemyPhase::to_wire(self : AlchemyPhase) -> String {
  match self {
    Plan => "plan"
    Runtime => "runtime"
  }
}

///|
/// Read Alchemy's ambient `ALCHEMY_PHASE` (`Plan` or `Runtime`).
///
/// - **Upstream**: `alchemy/Phase.ALCHEMY_PHASE`
pub fn[R] alchemy_phase() -> @Effect.Effect[AlchemyPhase, @Effect.NoError, R] {
  @Effect.unsafe_from_js(@ffi.ffi_lazy_effect(ffi_alchemy_phase)).map(fn(
    s : String,
  ) {
    if s == "runtime" {
      Runtime
    } else {
      Plan
    }
  })
}

///|
/// Read Alchemy's ambient `ALCHEMY_DEV` boolean (`true` under `alchemy dev`).
///
/// - **Upstream**: `alchemy/Phase.ALCHEMY_DEV`
pub fn[R] is_alchemy_dev() -> @Effect.Effect[Bool, @Effect.NoError, R] {
  @Effect.unsafe_from_js(@ffi.ffi_lazy_effect(ffi_is_alchemy_dev))
}

///|
/// Apply `plan` while rendering progress through any ambient `Cli` reporter.
///
/// - **Upstream**: `alchemy/Deploy.applyAndRender`
pub fn[A, R] apply_and_render(
  plan : Plan[A],
) -> @Effect.Effect[A, EngineError, R] {
  wrap_engine(@Effect.unsafe_from_js(ffi_apply_and_render(@ffi.js(plan))))
}
