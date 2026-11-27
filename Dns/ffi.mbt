/// - **Overlay**: JS FFI declarations for DNS target predicates, address record builders, and adapter bind/aliasSet.

///|
#module("alchemy/DNS/Adapter")
extern "js" fn ffi_is_hostname_target(target : @ffi.Js) -> Bool = "isHostnameTarget"

///|
#module("alchemy/DNS/Adapter")
extern "js" fn ffi_address_records(
  name : String,
  ipv4 : @ffi.Js,
  ipv6 : @ffi.Js,
) -> @ffi.Js = "addressRecords"

///|
#module("alchemy/DNS/Adapter")
extern "js" fn ffi_dns_bind(adapter : @ffi.Js, config : @ffi.Js) -> @ffi.Js = "bind"

///|
extern "js" fn ffi_alias_set_args(
  target : @ffi.Js,
  names : @ffi.Js,
  ipv6 : Bool,
) -> @ffi.Js =
  #| (target, names, ipv6) => ({ target, names, ipv6 })
