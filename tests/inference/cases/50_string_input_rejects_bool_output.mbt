// expect: error 4018 StringInput

///|
fn takes_name(name? : &@Alchemy.StringInput) -> Unit {
  ignore(name)
}

///|
fn case_err(o : @Alchemy.Output[Bool, @Effect.NoEnv]) -> Unit {
  takes_name(name=o)
}
