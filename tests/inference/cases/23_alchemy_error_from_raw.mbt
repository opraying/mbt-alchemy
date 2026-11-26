// expect: ok

///|
fn case_ok(err : @Effect.RawError) -> @Alchemy.AlchemyError {
  @Alchemy.AlchemyError::from_raw(err)
}
