// expect: ok

///|
fn[R] case_ok() -> @Effect.Effect[Int32, E1, R] {
  let e : @Effect.Effect[Int32, E1, @Effect.NoEnv] = @Effect.succeed(42)
  e.relax()
}
