// Runtime & surface tests for generated @Aws package.

///|
async test "Aws S3Bucket declaration, SQS consumer, and Output attrs" {
  let cls : @Alchemy.ResourceClass[Json] = @Alchemy.ResourceClass::make(
    "AWS.S3.Bucket",
  )
  let provider = @Alchemy.ProviderTag::succeed_json(
    cls,
    reconcile=fn(input) {
      @Effect.succeed(Json::object({ "bucketName": Json::string(input.id()) }))
    },
    delete=fn(_) { @Effect.succeed(()) },
  )
  let prog : @Effect.Effect[
    String,
    @Effect.NoError,
    @Effect.Provided[@Alchemy.StackSpec],
  ] = @Aws.s3_bucket(
    "logs",
    bucket_name="app-logs",
    versioning="Enabled",
    tags={ "env": "dev" },
  ).map(fn(b) {
    let _arn_eff = @Aws.api_gateway_api_key_arn(
      region="us-east-1",
      api_key_id="k1",
    )
    let _ = b.props_json()
    b.fqn()
  })
  let stack = @Alchemy.ConfiguredStack::create(
    "aws-unit-stack",
    providers=provider,
    state=@State.in_memory(),
    prog,
  )
  let out = @Async.wait(@Engine.deploy(stack, stage="test"))
  assert_eq(out, "logs")
  let _prov = @Aws.s3_bucket_provider()
  let _sqs = @Aws.sqs_cancel_message_move_task_http()
}
