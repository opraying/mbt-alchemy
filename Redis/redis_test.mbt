// Unit tests for generated @Redis package error matchers and client builders.

///|
test "Redis error predicates match AlchemyError tags" {
  let err : @Alchemy.AlchemyError = RawAlchemyError(
    tag="CommandError",
    reason=None,
    message="ERR wrong number of arguments",
  )
  assert_true(@Redis.is_command_error(err))
  assert_false(@Redis.is_protocol_error(err))
  assert_false(@Redis.is_reply_error(err))
  let _client : @Effect.Effect[_, _, @Alchemy.StackServices] = @Redis.make(
    url=Json::string("redis://localhost:6379"),
  )
}
