// Unit tests for generated @Domain package helpers.

///|
test "Domain aggregate helpers construct Effects" {
  let _cmd : @Effect.Effect[_, _, @Alchemy.StackServices] = @Domain.aggregate_command_id_for()
  let _agg : @Effect.Effect[_, _, @Alchemy.StackServices] = @Domain.aggregate_make(
    name=Json::string("Order"),
    definition=Json::object({}),
  )
}
