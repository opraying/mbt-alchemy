// Unit tests for opraying/alchemy/Util.

///|
async test "Util dedent, camel_case_key, stable_stringify, and sha256" {
  let raw =
    #|    hello
    #|      world
  let s = @Util.dedent(raw)
  assert_eq(s, "hello\n  world")
  assert_eq(@Util.camel_case_key("max_retry_attempts"), "maxRetryAttempts")
  let a = @Util.stable_stringify(
    Json::object({ "b": Json::number(2.0), "a": Json::number(1.0) }),
  )
  let b = @Util.stable_stringify(
    Json::object({ "a": Json::number(1.0), "b": Json::number(2.0) }),
  )
  assert_eq(a, b)
  let digest = @Async.wait(@Util.sha256("alchemy"))
  assert_eq(digest.length(), 64)
}

///|
async test "Util casing, normalization, equality, base64, CIDR, path, md5, and redaction work" {
  assert_eq(
    @Util.to_camel_case_json(Json::object({ "foo_bar": Json::number(1.0) })),
    Json::object({ "fooBar": Json::number(1.0) }),
  )
  assert_eq(
    @Util.strip_null_fields_json(
      Json::object({ "a": Json::number(1.0), "b": Json::null() }),
    ),
    Json::object({ "a": Json::number(1.0) }),
  )
  assert_eq(
    @Util.stable_value(
      Json::object({ "b": Json::number(1.0), "a": Json::number(2.0) }),
    ).stringify(),
    "{\"a\":2,\"b\":1}",
  )
  assert_true(@Util.records_equal({ "k": "v" }, { "k": "v" }))
  assert_false(@Util.records_equal({ "k": "v" }, { "k": "x" }))
  assert_false(
    @Util.subset_differs(
      Json::object({ "a": Json::number(1.0) }),
      Json::object({ "a": Json::number(1.0), "b": Json::number(2.0) }),
    ),
  )
  assert_true(
    @Util.subset_differs(
      Json::object({ "a": Json::number(1.0) }),
      Json::object({ "a": Json::number(2.0) }),
    ),
  )
  assert_true(@Util.array_equals_unordered(["b", "a"], ["a", "b"]))
  assert_false(@Util.array_equals_unordered(["a"], ["b"]))

  let b64 = @Util.bytes_to_base64(b"hello")
  assert_eq(b64, "aGVsbG8=")
  assert_eq(@Util.base64_to_bytes(b64), b"hello")

  assert_eq(@Util.canonical_cidr("192.168.1.5/24"), "192.168.1.0/24")
  assert_true(@Util.is_path_within("src", "src/index.ts", "/workspace"))
  assert_false(@Util.is_path_within("src", "../etc/passwd", "/workspace"))

  assert_eq(@Async.wait(@Util.md5("hello")), "5d41402abc4b2a76b9719d911017c592")
  assert_eq(
    @Async.wait(@Util.md5_bytes(b"hello")),
    "5d41402abc4b2a76b9719d911017c592",
  )

  assert_eq(@Util.default_redaction_marker, "<redacted>")
  assert_eq(@Util.redaction_marker(["supersecret"]), "<redacted>")
  assert_eq(
    @Util.redact_text("token=supersecret!", ["supersecret"]),
    "token=<redacted>!",
  )
  assert_eq(
    @Util.redact_json("{\"token\":\"supersecret\"}", ["supersecret"]),
    "{\"token\":\"<redacted>\"}",
  )
}
