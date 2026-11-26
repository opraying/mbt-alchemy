// Runtime tests for generated @Sql package.

///|
async test "Sql connection source digest runs lazily" {
  let out = @Async.wait(
    @Sql.connection_source_digest(
      source=Json::string("postgres://localhost/app"),
    ),
  )
  assert_true(out != Json::null())
  let _deferred : @Effect.Effect[_, _, @Alchemy.StackServices] = @Sql.deferred_client_make_deferred_client(
    options=Json::object({}),
  )
}
