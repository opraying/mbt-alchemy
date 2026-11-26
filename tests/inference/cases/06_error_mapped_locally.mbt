// expect: ok

///|
fn[R] case_ok() -> @Effect.Effect[Int32, E1, R] {
  f2(1).map_error(fn(_) { A1 }).map(fn(s) { s.length() })
}
