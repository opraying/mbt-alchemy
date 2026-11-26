// expect: ok

///|
fn takes_tags(tags? : &@Alchemy.StringListInput) -> Unit {
  ignore(tags)
}

///|
fn case_ok(
  o : @Alchemy.Output[Array[String], @Effect.NoEnv],
  xs : Array[String],
) -> Unit {
  takes_tags(tags=["a", "b"])
  takes_tags(tags=xs[:])
  takes_tags(tags=o)
}
