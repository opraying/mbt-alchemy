// Runtime & surface tests for generated @Stripe package.

///|
async test "Stripe Customer resource deploy and provider" {
  let cls : @Alchemy.ResourceClass[Json] = @Alchemy.ResourceClass::make(
    "Stripe.Customer",
  )
  let provider = @Alchemy.ProviderTag::succeed_json(
    cls,
    reconcile=fn(input) {
      @Effect.succeed(Json::object({ "id": Json::string("cus_" + input.id()) }))
    },
    delete=fn(_) { @Effect.succeed(()) },
  )
  let prog : @Effect.Effect[
    String,
    @Effect.NoError,
    @Effect.Provided[@Alchemy.StackSpec],
  ] = @Stripe.customer("billing", name="Acme Billing", email="ops@acme.test").map(
    fn(c) {
      let _id_out = c.id()
      c.fqn()
    },
  )
  let stack = @Alchemy.ConfiguredStack::create(
    "stripe-unit-stack",
    providers=provider,
    state=@State.in_memory(),
    prog,
  )
  let fqn = @Async.wait(@Engine.deploy(stack, stage="test"))
  assert_eq(fqn, "billing")
  let _prov = @Stripe.customer_provider()
}
