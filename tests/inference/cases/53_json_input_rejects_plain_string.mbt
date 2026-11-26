// expect: error 4018 JsonInput

///|
fn takes_rules(rules? : &@Alchemy.JsonInput) -> Unit {
  ignore(rules)
}

///|
fn case_err() -> Unit {
  takes_rules(rules="not-json")
}
