// expect: ok

///|
fn case_ok(err : @Effect.RawError) -> @Engine.EngineError {
  @Engine.EngineError::from_raw(err)
}
