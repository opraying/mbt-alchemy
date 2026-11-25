// Unit tests for generated @Domain package helpers.

///|
test "Domain aggregate helpers construct Effects" {
  let _cmd = @Domain.aggregate_command_id_for()
  let _agg = @Domain.aggregate_make(
    name=Json::string("Order"),
    definition=Json::object({}),
  )
}
