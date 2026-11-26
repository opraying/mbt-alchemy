// expect: ok

///|
fn case_ok(
  cfg : @Dns.DnsConfig,
) -> @Effect.Effect[@Dns.DnsAdapter, @Dns.DnsError, @Effect.NoEnv] {
  @Dns.resolve(cfg)
}
