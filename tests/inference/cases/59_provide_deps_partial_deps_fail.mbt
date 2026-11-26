// import: Cloudflare
// expect: error 4018 HasCredentials
// Deps that only provide CloudflareEnvironment leave Credentials unproven.

///|
fn case_err() -> @Effect.Layer[
  @Effect.Provided[@Alchemy.ProviderOf[@Cloudflare.R2Bucket]],
  @Effect.NoError,
  @Alchemy.StackServices,
] {
  @Alchemy.provide_deps(
    @Cloudflare.r2_bucket_provider(),
    @Cloudflare.from_profile(),
  )
}
