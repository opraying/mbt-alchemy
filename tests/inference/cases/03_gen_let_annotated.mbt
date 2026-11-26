// expect: ok

///|
fn[R] case_ok() -> @Effect.Effect[Int32, E1, R] {
  let e : @Effect.Effect[Int32, E1, R] = @Effect.gen(g => f1(1).bind(g))
  e
}
