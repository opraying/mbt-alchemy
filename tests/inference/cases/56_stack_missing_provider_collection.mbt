// import: Cloudflare Aws
// expect: error 4018 HasProviders
// An AWS bundle cannot deploy a Cloudflare resource: the gap is a compile error, not a runtime one.

///|
fn case_err() -> @Alchemy.ConfiguredStack[String] {
  @Alchemy.ConfiguredStack::create(
    "inf-stack",
    providers=@Aws.providers(),
    state=@State.in_memory(),
    @Cloudflare.r2_bucket("assets").map(fn(b) { b.fqn() }),
  )
}
