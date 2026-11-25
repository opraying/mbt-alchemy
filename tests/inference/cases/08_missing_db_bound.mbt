// expect: error 4018 Type R does not implement trait HasDb: HasDb is missing from its declaration
fn[R : HasLog] case_err(x : Int) -> @Effect.Effect[Int, E1, R] {
  both(x)
}
