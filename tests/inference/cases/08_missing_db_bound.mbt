// expect: error 4018 Type R does not implement trait HasDb: HasDb is missing from its declaration

///|
fn[R : HasLog] case_err(x : Int32) -> @Effect.Effect[Int32, E1, R] {
  both(x)
}
