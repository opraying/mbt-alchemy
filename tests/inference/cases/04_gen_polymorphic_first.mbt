// expect: error 4018 Type R does not implement trait HasLog
fn[R] case_err() -> @Effect.Effect[Int, E1, R] {
  @Effect.gen(g => {
    let _ = @Effect.succeed(1).bind(g)
    log("hi").bind(g)
    2
  })
}
