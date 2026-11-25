// expect: ok
fn[R : HasDb + HasLog] case_ok(x : Int) -> @Effect.Effect[Int, E1, R] {
  @Effect.gen(g => {
    log("hi").bind(g)
    db().bind(g).n + f1(x).bind(g)
  })
}
