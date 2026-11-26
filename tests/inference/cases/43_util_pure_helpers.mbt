// expect: ok

///|
fn case_ok() -> (
  String,
  String,
  @Effect.Effect[String, @Effect.NoError, @Effect.NoEnv],
) {
  (
    @Util.dedent("  a\n  b"),
    @Util.camel_case_key("hello_world"),
    @Util.sha256("x"),
  )
}
