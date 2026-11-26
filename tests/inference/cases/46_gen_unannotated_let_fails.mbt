// expect: error 4018 does not implement trait HasLog

///|
fn case_err() -> Unit {
  ignore(@Effect.gen(g => log("hi").bind(g)))
}
