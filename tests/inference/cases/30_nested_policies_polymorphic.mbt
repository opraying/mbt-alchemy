// expect: ok

///|
fn[R] case_ok(
  eff : @Effect.Effect[Int32, @Alchemy.AlchemyError, R],
) -> @Effect.Effect[Int32, @Alchemy.AlchemyError, R] {
  @Alchemy.remote(
    @Alchemy.protect(@Alchemy.adopt(@Alchemy.destroy_policy(eff))),
  )
}
