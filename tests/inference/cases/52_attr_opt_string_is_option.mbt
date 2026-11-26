// expect: error 4014 Mismatch

///|
fn case_err(
  r : @Alchemy.Resource[Json],
) -> @Alchemy.Output[String, @Effect.NoEnv] {
  r.attr_opt_string("bucketName")
}
