// Runtime & surface tests for generated @Stripe package.

///|
async test "Stripe Customer resource deploy and provider" {
  let cls : @Alchemy.ResourceClass[Json] = @Alchemy.ResourceClass::make(
    "Stripe.Customer",
  )
  let provider = @Stripe.Providers::unsafe_from_layer(
    @Alchemy.ProviderTag::succeed_json(
      cls,
      reconcile=fn(input) {
        @Effect.succeed(
          Json::object({ "id": Json::string("cus_" + input.id()) }),
        )
      },
      delete=fn(_) { @Effect.succeed(()) },
    ),
  )
  let prog : @Effect.Effect[
    String,
    @Effect.NoError,
    @Alchemy.StackEnv[@Stripe.Providers],
  ] = @Stripe.customer("billing", name="Acme Billing", email="ops@acme.test").map(fn(
      c,
    ) {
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
  // Individual provider layers need family services (`Credentials`, …) that only the bundle
  // supplies; the bundle itself needs nothing beyond `StackServices`.
  let _bundle : @Effect.Layer[@Stripe.Providers, _, @Alchemy.StackServices] = @Stripe.providers()
}
