// expect: ok
fn[R] case_ok(eff : @Effect.Effect[Int, @Alchemy.AlchemyError, R]) -> @Effect.Effect[Int, @Alchemy.AlchemyError, R] {
  @Alchemy.remote(
    @Alchemy.protect(
      @Alchemy.adopt(
        @Alchemy.destroy_policy(eff),
      ),
    ),
  )
}
