// expect: ok

///|
fn[R] case_ok(x : Int32) -> @Effect.Effect[Int32, E1, R] {
  f1(x).map(fn(n) { n + 1 })
}
