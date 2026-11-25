// expect: error 4014 Expr Type Mismatch
fn[R] case_err() -> @Effect.Effect[Int, E1, R] {
  let e : @Effect.Effect[Int, E1, @Effect.NoEnv] = @Effect.succeed(42)
  e
}
