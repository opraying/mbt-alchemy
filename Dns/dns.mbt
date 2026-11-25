/// - **Overlay**: Pluggable DNS configuration, records, targets, and adapter resolution over `alchemy/DNS`.

///|
/// Errors raised by DNS adapter registration or record validation.
#derive(Eq, @debug.Debug)
pub(all) suberror DnsError {
  DnsAdapterError(message~ : String)
  DnsAdapterNotRegistered(adapter_type~ : String, message~ : String)
  RawDnsError(tag~ : String, message~ : String)
}

///|
pub extend DnsError with Eq::{equal, not_equal}

///|
pub extend DnsError with @debug.Debug::{to_repr}

///|
pub impl Show for DnsError with fn output(self, logger) {
  logger.write_string(self.message())
}

///|
pub extend DnsError with Show::{to_string, output}

///|
/// Return the message of a `DnsError`.
///
/// - **Extension**: MoonBit `suberror` accessor helper in `opraying/alchemy/Dns`.
pub fn DnsError::message(self : DnsError) -> String {
  match self {
    DnsAdapterError(message~) => message
    DnsAdapterNotRegistered(message~, ..) => message
    RawDnsError(message~, ..) => message
  }
}

///|
/// Supported DNS record types published by adapters.
#derive(Eq, @debug.Debug)
pub(all) enum DnsRecordType {
  A
  AAAA
  CNAME
  TXT
}

///|
pub extend DnsRecordType with Eq::{equal, not_equal}

///|
pub extend DnsRecordType with @debug.Debug::{to_repr}

///|
pub impl Show for DnsRecordType with fn output(self, logger) {
  logger.write_string(self.to_wire())
}

///|
pub extend DnsRecordType with Show::{to_string, output}

///|
/// Return the wire DNS record type (`"A"`, `"AAAA"`, `"CNAME"`, or `"TXT"`).
///
/// - **Upstream**: `alchemy/DNS.DnsRecordType`
pub fn DnsRecordType::to_wire(self : DnsRecordType) -> String {
  match self {
    A => "A"
    AAAA => "AAAA"
    CNAME => "CNAME"
    TXT => "TXT"
  }
}

///|
/// Serializable DNS configuration selecting a registered DNS host adapter.
#derive(Eq, @debug.Debug)
pub(all) struct DnsConfig {
  adapter_type : String
  zone : String?
  options : Json?
}

///|
pub extend DnsConfig with Eq::{equal, not_equal}

///|
pub extend DnsConfig with @debug.Debug::{to_repr}

///|
/// Construct a `DnsConfig` matching upstream `{ type, zone?, options? }`.
///
/// - **Upstream**: `alchemy/DNS.DnsConfig`
pub fn DnsConfig::new(
  adapter_type : String,
  zone? : String,
  options? : Json,
) -> DnsConfig {
  { adapter_type, zone, options }
}

///|
/// Convert `DnsConfig` into JS representation expected by `alchemy/DNS.resolve`.
///
/// - **Upstream**: `alchemy/DNS.DnsConfig`
pub fn DnsConfig::to_json(self : DnsConfig) -> Json {
  let obj : Map[String, Json] = { "type": Json::string(self.adapter_type) }
  match self.zone {
    Some(z) => obj["zone"] = Json::string(z)
    None => ()
  }
  match self.options {
    Some(o) => obj["options"] = o
    None => ()
  }
  Json::object(obj)
}

///|
/// A single DNS record to publish.
#derive(Eq, @debug.Debug)
pub(all) struct DnsRecord {
  name : String
  record_type : DnsRecordType
  value : String
  ttl : Int?
}

///|
pub extend DnsRecord with Eq::{equal, not_equal}

///|
pub extend DnsRecord with @debug.Debug::{to_repr}

///|
/// Convert a `DnsRecord` into Alchemy wire JSON.
///
/// - **Upstream**: `alchemy/DNS.DnsRecord`
pub fn DnsRecord::to_json(self : DnsRecord) -> Json {
  let obj : Map[String, Json] = {
    "name": Json::string(self.name),
    "type": Json::string(self.record_type.to_wire()),
    "value": Json::string(self.value),
  }
  match self.ttl {
    Some(t) => obj["ttl"] = Json::number(t.to_double())
    None => ()
  }
  Json::object(obj)
}

///|
/// Target for a DNS alias: either a CNAME/Route53 alias hostname or IP addresses.
#derive(Eq, @debug.Debug)
pub(all) enum DnsAliasTarget {
  Hostname(hostname~ : String, hosted_zone_id~ : String?, evaluate_health~ : Bool)
  Address(ipv4~ : Array[String], ipv6~ : Array[String])
}

///|
pub extend DnsAliasTarget with Eq::{equal, not_equal}

///|
pub extend DnsAliasTarget with @debug.Debug::{to_repr}

///|
/// Opaque runtime handle to a resolved `DnsAdapter`.
#external
pub type DnsAdapter

///|
#module("alchemy/DNS/Adapter")
extern "js" fn ffi_normalize_dns_name(name : String) -> String = "normalizeDnsName"

///|
#module("alchemy/DNS/Adapter")
extern "js" fn ffi_dns_resolve(config : @ffi.Js) -> @ffi.Js = "resolve"

///|
#module("alchemy/DNS/Adapter")
extern "js" fn ffi_dns_adapter_layer(
  adapter_type : String,
  adapter : @ffi.Js,
) -> @ffi.Js = "adapterLayer"

///|
#module("alchemy/DNS/Adapter")
extern "js" fn ffi_dns_alias_records(
  name : String,
  target : @ffi.Js,
) -> @ffi.Js = "aliasRecords"

///|
/// Normalize a DNS hostname: lowercase with no trailing dot.
///
/// - **Upstream**: `alchemy/DNS.normalizeDnsName`
pub fn normalize_dns_name(name : String) -> String {
  ffi_normalize_dns_name(name)
}

///|
/// Convert a `DnsAliasTarget` to JS `{ hostname, ... }` or `{ ipv4, ipv6 }`.
fn target_to_js(target : DnsAliasTarget) -> @ffi.Js {
  match target {
    Hostname(hostname~, hosted_zone_id~, evaluate_health~) => {
      let obj = @ffi.ffi_obj_new()
      @ffi.ffi_obj_set(obj, "hostname", @ffi.js(hostname))
      match hosted_zone_id {
        Some(hz) => {
          let r53 = @ffi.ffi_obj_new()
          @ffi.ffi_obj_set(r53, "hostedZoneId", @ffi.js(hz))
          @ffi.ffi_obj_set(
            r53,
            "evaluateTargetHealth",
            @ffi.js(evaluate_health),
          )
          @ffi.ffi_obj_set(obj, "route53Alias", r53)
        }
        None => ()
      }
      obj
    }
    Address(ipv4~, ipv6~) => {
      let obj = @ffi.ffi_obj_new()
      @ffi.ffi_obj_set(
        obj,
        "ipv4",
        @ffi.js(FixedArray::from_array(ipv4)),
      )
      @ffi.ffi_obj_set(
        obj,
        "ipv6",
        @ffi.js(FixedArray::from_array(ipv6)),
      )
      obj
    }
  }
}

///|
/// Compute the `CNAME` or `A`/`AAAA` records representing `name -> target`.
///
/// - **Upstream**: `alchemy/DNS.aliasRecords`
pub fn alias_records(name : String, target : DnsAliasTarget) -> Json {
  @ffi.ffi_js_to_json(ffi_dns_alias_records(name, target_to_js(target)))
}

///|
extern "js" fn ffi_make_dns_adapter(
  on_alias : (String, @ffi.Js) -> @ffi.Js,
  on_alias_set : (String, @ffi.Js) -> @ffi.Js,
  on_records : (String, @ffi.Js) -> @ffi.Js,
) -> @ffi.Js =
  #| (onAlias, onAliasSet, onRecords) => ({
  #|   alias: (id, args) => onAlias(id, args),
  #|   aliasSet: (id, args) => onAliasSet(id, args),
  #|   records: (id, args) => onRecords(id, args),
  #| })

///|
/// Register a `DnsAdapter` implementation under `adapter_type`.
///
/// - **Upstream**: `alchemy/DNS.adapterLayer`
pub fn adapter_layer(
  adapter_type : String,
  alias_fn~ : (String, Json) -> @Effect.Effect[Unit, @Effect.NoError, @Effect.NoEnv],
  alias_set_fn~ : (String, Json) -> @Effect.Effect[
    @Alchemy.Resource[Json],
    @Effect.NoError,
    @Effect.NoEnv,
  ],
  records_fn~ : (String, Json) -> @Effect.Effect[Unit, @Effect.NoError, @Effect.NoEnv],
) -> @Effect.Layer[@Effect.NoEnv, DnsError, @Effect.NoEnv] {
  let adapter = ffi_make_dns_adapter(
    fn(id, args) { @ffi.js(alias_fn(id, @ffi.ffi_js_to_json(args))) },
    fn(id, args) { @ffi.js(alias_set_fn(id, @ffi.ffi_js_to_json(args))) },
    fn(id, args) { @ffi.js(records_fn(id, @ffi.ffi_js_to_json(args))) },
  )
  @Effect.unsafe_layer_from_js(ffi_dns_adapter_layer(adapter_type, adapter))
}

///|
/// Resolve a registered `DnsAdapter` bound to `config.zone` and `config.options`.
///
/// - **Upstream**: `alchemy/DNS.resolve`
pub fn[R] resolve(
  config : DnsConfig,
) -> @Effect.Effect[DnsAdapter, DnsError, R] {
  let raw : @Effect.Effect[DnsAdapter, DnsError, R] = @Effect.unsafe_from_js(
    ffi_dns_resolve(@ffi.ffi_json_to_js(config.to_json())),
  )
  raw.decode_error_raw(fn(r) {
    let msg = r.message()
    match r.tag() {
      "DnsAdapterNotRegistered" =>
        DnsAdapterNotRegistered(adapter_type=config.adapter_type, message=msg)
      "DnsAdapterError" => DnsAdapterError(message=msg)
      _ => RawDnsError(tag=r.tag(), message=msg)
    }
  })
}

///|
/// Declare alias records using a resolved `DnsAdapter`.
///
/// - **Upstream**: `alchemy/DNS.DnsAdapter.alias`
pub fn[R] DnsAdapter::create_alias(
  self : DnsAdapter,
  id : String,
  name : String,
  target : DnsAliasTarget,
  ipv6~ : Bool = false,
) -> @Effect.Effect[Unit, DnsError, R] {
  let args = @ffi.ffi_obj_new()
  @ffi.ffi_obj_set(args, "name", @ffi.js(name))
  @ffi.ffi_obj_set(args, "target", target_to_js(target))
  @ffi.ffi_obj_set(args, "ipv6", @ffi.js(ipv6))
  let raw : @Effect.Effect[Unit, DnsError, R] = @Effect.unsafe_from_js(
    @ffi.ffi_method2(@ffi.js(self), "alias", @ffi.js(id), args),
  )
  raw.decode_error_raw(fn(r) {
    DnsAdapterError(message=r.message())
  })
}

///|
/// Declare explicit DNS records using a resolved `DnsAdapter`.
///
/// - **Upstream**: `alchemy/DNS.DnsAdapter.records`
pub fn[R] DnsAdapter::records(
  self : DnsAdapter,
  id : String,
  records : ArrayView[DnsRecord],
  retain~ : Bool = false,
) -> @Effect.Effect[Unit, DnsError, R] {
  let args = @ffi.ffi_obj_new()
  let encoded = FixedArray::from_iter(
    records.iter().map(fn(r) { @ffi.ffi_json_to_js(r.to_json()) }),
  )
  @ffi.ffi_obj_set(args, "records", @ffi.js(encoded))
  @ffi.ffi_obj_set(args, "retain", @ffi.js(retain))
  let raw : @Effect.Effect[Unit, DnsError, R] = @Effect.unsafe_from_js(
    @ffi.ffi_method2(@ffi.js(self), "records", @ffi.js(id), args),
  )
  raw.decode_error_raw(fn(r) {
    DnsAdapterError(message=r.message())
  })
}
