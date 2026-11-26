// expect: error 4014 Expr Type Mismatch

///|
fn[R] case_err() -> @Effect.Effect[Int32, E1, R] {
  let e : @Effect.Effect[Int32, E1, @Effect.NoEnv] = @Effect.succeed(42)
  e
}
