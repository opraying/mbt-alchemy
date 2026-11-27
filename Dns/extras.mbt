/// - **Overlay**: Additional DNS target predicates, address record builders, and adapter bind/aliasSet helpers.

///|
fn dns_error_from_raw(e : @Effect.RawError) -> DnsError {
  match e.tag() {
    "DnsAdapterError" => DnsAdapterError(message=e.message())
    "DnsAdapterNotRegistered" =>
      DnsAdapterNotRegistered(adapter_type="", message=e.message())
    tag => RawDnsError(tag~, message=e.message())
  }
}

///|
/// Return `true` if `target` is a `Hostname` (CNAME / Route 53 alias) target.
///
/// - **Upstream**: `alchemy/DNS/Adapter.isHostnameTarget`
pub fn is_hostname_target(target : DnsAliasTarget) -> Bool {
  ffi_is_hostname_target(target_to_js(target))
}

///|
/// Build `A` and `AAAA` `DnsRecord` JSON entries for explicit IPv4/IPv6 address arrays.
///
/// - **Upstream**: `alchemy/DNS/Adapter.addressRecords`
pub fn address_records(
  name : String,
  ipv4~ : ArrayView[String] = [],
  ipv6~ : ArrayView[String] = [],
) -> Json {
  let v4 = @ffi.ffi_array_from_fixed(
    FixedArray::from_iter(ipv4.iter().map(@ffi.js)),
  )
  let v6 = @ffi.ffi_array_from_fixed(
    FixedArray::from_iter(ipv6.iter().map(@ffi.js)),
  )
  @ffi.ffi_js_to_json(ffi_address_records(name, v4, v6))
}

///|
/// Wrap `self` so every call automatically supplies `zone` and `options` from `config`.
///
/// - **Upstream**: `alchemy/DNS/Adapter.bind`
pub fn DnsAdapter::bind(self : DnsAdapter, config : DnsConfig) -> DnsAdapter {
  ffi_dns_bind(@ffi.js(self), @ffi.ffi_json_to_js(config.to_json())).cast()
}

///|
/// Declare an extensible DNS alias set targeting `target` across `names`.
///
/// - **Upstream**: `alchemy/DNS/Adapter.DnsAdapter.aliasSet`
pub fn[R] DnsAdapter::alias_set(
  self : DnsAdapter,
  id : String,
  target : DnsAliasTarget,
  names~ : ArrayView[String] = [],
  ipv6~ : Bool = false,
) -> @Effect.Effect[@Alchemy.Resource[Json], DnsError, R] {
  let names_js = @ffi.ffi_array_from_fixed(
    FixedArray::from_iter(names.iter().map(@ffi.js)),
  )
  let raw : @Effect.Effect[@Alchemy.Resource[Json], @Effect.RawError, R] = @Effect.unsafe_from_js(
    @ffi.ffi_method2(
      @ffi.js(self),
      "aliasSet",
      @ffi.js(id),
      ffi_alias_set_args(target_to_js(target), names_js, ipv6),
    ),
  )
  raw.map_error(dns_error_from_raw)
}
