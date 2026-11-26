// expect: ok

///|
fn case_ok() -> @Effect.Effect[
  @Alchemy.Resource[Json],
  @Effect.NoError,
  @Effect.Provided[@Alchemy.StackSpec],
] {
  let cls : @Alchemy.ResourceClass[Json] = @Alchemy.ResourceClass::make(
    "Inf.DB",
  )
  @Alchemy.retain(
    @Alchemy.renamed_id(cls.create_json("db", Json::object({})), "old_db"),
  )
}
