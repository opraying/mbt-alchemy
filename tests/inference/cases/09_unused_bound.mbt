// expect: warning 53 unused_trait_bound

///|
fn[R : HasDb] case_warn(x : Int32) -> @Effect.Effect[Int32, E1, R] {
  f1(x)
}
