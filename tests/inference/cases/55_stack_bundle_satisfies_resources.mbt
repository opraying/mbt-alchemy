// import: Cloudflare
// expect: ok
// The family bundle needs only StackServices and proves @Cloudflare.HasProviders for the program.

///|
fn case_ok() -> @Alchemy.ConfiguredStack[String] {
  @Alchemy.ConfiguredStack::create(
    "inf-stack",
    providers=@Cloudflare.providers(),
    state=@State.in_memory(),
    @Cloudflare.r2_bucket("assets").map(fn(b) { b.fqn() }),
  )
}
