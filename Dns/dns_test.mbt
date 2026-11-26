// Unit tests for opraying/alchemy/Dns.

///|
async test "Dns normalize_dns_name, alias_records, and adapter registration" {
  assert_eq(@Dns.normalize_dns_name("API.Example.COM."), "api.example.com")
  let cname = @Dns.alias_records(
    "api.example.com",
    @Dns.DnsAliasTarget::Hostname(
      hostname="d123.cloudfront.net",
      hosted_zone_id=None,
      evaluate_health=false,
    ),
  )
  assert_eq(
    cname,
    Json::array([
      Json::object({
        "name": Json::string("api.example.com"),
        "type": Json::string("CNAME"),
        "value": Json::string("d123.cloudfront.net"),
      }),
    ]),
  )

  let seen : Array[String] = []
  let dummy_cls : @Alchemy.ResourceClass[Json] = @Alchemy.ResourceClass::make(
    "Mock.DnsSet",
  )
  let layer : @Effect.Layer[@Effect.NoEnv, @Dns.DnsError, @Effect.NoEnv] = @Dns.adapter_layer(
    "Mock.DNS",
    alias_fn=fn(id, _args) {
      seen.push("alias:" + id)
      @Effect.succeed(())
    },
    alias_set_fn=fn(id, _args) { dummy_cls.create_empty(id) },
    records_fn=fn(id, _args) {
      seen.push("records:" + id)
      @Effect.succeed(())
    },
  )
  let cfg = @Dns.DnsConfig::new("Mock.DNS", zone="example.com")
  let eff : @Effect.Effect[Unit, @Dns.DnsError, @Effect.NoEnv] = @Dns.resolve(
      cfg,
    )
    .flat_map(fn(adapter) {
      adapter
      .create_alias(
        "root",
        "example.com",
        @Dns.DnsAliasTarget::Hostname(
          hostname="edge.example.net",
          hosted_zone_id=None,
          evaluate_health=false,
        ),
      )
      .flat_map(fn(_) {
        adapter.records("txt", [
          {
            name: "_verify.example.com",
            record_type: @Dns.DnsRecordType::TXT,
            value: "token=1",
            ttl: Some(60),
          },
        ])
      })
    })
    .provide_layer(layer)
  @Async.wait(eff)
  assert_eq(seen, ["alias:root", "records:txt"])
}
