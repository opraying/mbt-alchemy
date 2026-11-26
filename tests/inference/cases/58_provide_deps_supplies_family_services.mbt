// import: Cloudflare
// expect: ok
// provide_deps closes a provider's family requirements with a layer that outputs them.

///|
fn case_ok() -> @Effect.Layer[
  @Effect.Provided[@Alchemy.ProviderOf[@Cloudflare.R2Bucket]],
  @Alchemy.AlchemyError,
  @Alchemy.StackServices,
] {
  @Alchemy.provide_deps(
    @Cloudflare.r2_bucket_provider(),
    @Cloudflare.cloudflare_api_live(),
  )
}
