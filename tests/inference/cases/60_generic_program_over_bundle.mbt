// import: Cloudflare
// expect: ok
// A program written once against the capability bound runs in any environment that proves it.

///|
fn[R : @Cloudflare.HasProviders] app() -> @Effect.Effect[
  String,
  @Effect.NoError,
  R,
] {
  @Cloudflare.r2_bucket("assets").map(fn(b) { b.fqn() })
}

///|
fn case_ok() -> @Alchemy.ConfiguredStack[String] {
  @Alchemy.ConfiguredStack::create(
    "inf-stack",
    providers=@Cloudflare.providers(),
    state=@State.in_memory(),
    app(),
  )
}
