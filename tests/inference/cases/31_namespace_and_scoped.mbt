// expect: ok

///|
fn[R] case_ok(
  eff : @Effect.Effect[Int32, @Effect.NoError, R],
) -> @Effect.Effect[Int32, @Effect.NoError, R] {
  @Alchemy.namespace_push("prod", @Alchemy.namespace_set("api", eff))
}
