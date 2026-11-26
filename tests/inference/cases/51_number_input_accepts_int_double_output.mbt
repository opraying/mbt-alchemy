// expect: ok

///|
fn takes_count(count~ : &@Alchemy.NumberInput) -> Unit {
  ignore(count)
}

///|
fn case_ok(o : @Alchemy.Output[Double, @Effect.NoEnv]) -> Unit {
  takes_count(count=3)
  takes_count(count=2.5)
  takes_count(count=o)
}
