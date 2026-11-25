// expect: ok
fn[R] case_ok(x : Int) -> @Effect.Effect[Int, E1, R] {
  f1(x).map(fn(n) { n + 1 })
}
