// import: Cloudflare
// expect: error 4018 HasCredentials
// A lone provider layer needs Credentials/CloudflareEnvironment that StackServices lacks.

///|
fn case_err() -> @Effect.Layer[
  @Effect.Provided[@Alchemy.ProviderOf[@Cloudflare.R2Bucket]],
  @Effect.NoError,
  @Alchemy.StackServices,
] {
  @Cloudflare.r2_bucket_provider()
}
