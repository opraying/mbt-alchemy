// expect: error 4014 Expr Type Mismatch

///|
fn[R] case_err() -> @Effect.Effect[Int32, E1, R] {
  f2(1).map(fn(s) { s.length() })
}
