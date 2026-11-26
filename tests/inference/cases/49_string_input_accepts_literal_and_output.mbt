// expect: ok

///|
fn takes_name(name? : &@Alchemy.StringInput) -> Unit {
  ignore(name)
}

///|
fn case_ok(o : @Alchemy.Output[String, @Effect.NoEnv]) -> Unit {
  takes_name(name="literal")
  takes_name(name=o)
  takes_name(name=o.map(fn(s) { s + "-suffix" }))
}
