// expect: warning 53 unused_trait_bound
fn[R : HasDb] case_warn(x : Int) -> @Effect.Effect[Int, E1, R] {
  f1(x)
}
