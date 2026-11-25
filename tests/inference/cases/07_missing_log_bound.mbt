// expect: error 4018 Type R does not implement trait HasLog: HasLog is missing from its declaration
fn[R : HasDb] case_err(x : Int) -> @Effect.Effect[Int, E1, R] {
  both(x)
}
