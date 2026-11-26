// expect: ok

///|
fn case_ok(err : @Engine.EngineError) -> String {
  err.message()
}
