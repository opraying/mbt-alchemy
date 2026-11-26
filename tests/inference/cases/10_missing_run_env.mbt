// expect: error 4018 does not implement trait HasDb

///|
fn case_err() -> @Effect.Effect[Int32, E1, @Effect.NoEnv] {
  @Effect.gen(g => {
    let _ = f1(1).bind(g)
    db().bind(g).n
  })
}
