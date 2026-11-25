// Tests for scripts/gen-schema.mjs derive macro.

///|
test "derived @schema struct and tagged union roundtrip JSON" {
  let codec = @Schema.from_json_string(@schema_derive.stack_config_schema())
  let raw = "{\"name\":\"core\",\"stageName\":\"prod\",\"retries\":3}"
  let cfg = codec.decode_sync(raw)
  assert_eq(cfg.name, "core")
  assert_eq(cfg.stage_name, "prod")
  assert_eq(cfg.retries, Some(3))

  let ev_codec = @Schema.from_json_string(@schema_derive.deploy_event_schema())
  let ev = ev_codec.decode_sync("{\"_tag\":\"Planned\",\"count\":4}")
  assert_true(ev is @schema_derive.DeployEvent::Planned(count=4))
}
