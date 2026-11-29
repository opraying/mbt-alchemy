/// - **Overlay**: Stack environments over `alchemy/Stack`: the services a stack gives its
/// `providers` / `state` layers (`StackServices`) and its program (`StackEnv[P]`), the
/// provider service `ProviderOf[T]`, and `With[A, R]` for feeding dependency layers into
/// provider layers. Environments are phantom: no value of these types exists at run time;
/// capability methods are type-level proofs and are never called.

///|
/// The CLI interaction service (prompts, confirmations) (`alchemy/Interaction`). Phantom: used only as a requirement.
///
/// - **Upstream**: `alchemy/Interaction.Interaction`
#external
pub type Interaction

///|
/// Capability proof that `Interaction` is present in `R`.
pub(open) trait HasInteraction {
  fn interaction_cap(Self) -> @Effect.Provided[Interaction]
}

///|
pub impl HasInteraction for @Effect.Provided[Interaction] with fn interaction_cap(
  self,
) {
  self
}

///|
/// Convert one phantom proof into another. Capability methods are type-level proofs that are
/// never called; generated capability impls use this as their body.
///
/// - **Extension**: phantom-environment helper for generated capability impls.
pub fn[S, T] capability(proof : S) -> @Effect.Provided[T] = "%identity"

///|
/// The upstream `Provider<T>` service: the provider of resource handle type `T`
/// (`@Cloudflare.r2_bucket_provider()` outputs `Provided[ProviderOf[R2Bucket]]`).
///
/// - **Upstream**: `alchemy/Provider.Provider`
#external
pub type ProviderOf[T]

///|
/// The services `alchemy/Stack` gives the `providers` and `state` layers of a stack
/// (upstream `StackServices`: `Stack | Stage | Scope | FileSystem | Digest | SecureRandom |
/// Path | AlchemyContext | HttpClient | ChildProcessSpawner | AuthProviders | ProfileStore |
/// ArtifactStore | CredentialsStore | Interaction`). A provider layer whose requirements are
/// all in this set can be passed to `ConfiguredStack::create` directly; one that needs more
/// (`CloudflareEnvironment`, `Credentials`, …) must have those supplied first, e.g. with
/// `provide_deps`. Phantom.
///
/// - **Upstream**: `alchemy/Stack.StackServices`
#external
pub type StackServices

///|
/// The environment of a stack program: everything in `StackServices` plus the services the
/// stack's `providers` layer outputs (`P`). Provider-family capabilities (`@Cloudflare.HasProviders`,
/// …) are forwarded from `P` by impls generated in each provider package. Phantom.
///
/// - **Upstream**: `alchemy/Stack.StackEffect`
#external
pub type StackEnv[P]

///|
/// The provider-layer output part of a stack program environment (a type-level projection).
///
/// - **Extension**: phantom-environment helper for generated capability impls.
pub fn[P] StackEnv::providers(self : StackEnv[P]) -> P = "%identity"

///|
/// Read the typed `StackEnv[P]` context handle inside a stack program.
///
/// - **Extension**: typed `StackEnv[P]` accessor over `@Effect.context`.
pub fn[P] stack_env() -> @Effect.Effect[
  StackEnv[P],
  @Effect.NoError,
  StackEnv[P],
] {
  @Effect.context().map(fn(ctx) { @ffi.js(ctx).cast() })
}

///|
/// A stack program yielding `A` in the environment of providers `P`: the type of the last
/// argument of `ConfiguredStack::create`.
///
/// ```mbt nocheck
/// let prog : @Alchemy.StackProgram[String, @Cloudflare.Providers] = @Cloudflare.r2_bucket(
///   "assets",
/// ).map(fn(b) { b.fqn() })
/// ```
pub type StackProgram[A, P] = @Effect.Effect[A, @Effect.NoError, StackEnv[P]]

///|
/// A provider-layer environment made of dependency services `A` (provider-family services such
/// as `CloudflareEnvironment`) on top of an outer environment `R` (`StackServices`): family
/// capabilities forward to `A`, the core stack capabilities to `R`. Built by `provide_deps`.
/// Phantom.
///
/// - **Extension**: phantom environment for `Layer.provide` with a partial dependency layer.
#external
pub type With[A, R]

///|
/// The dependency part of a `With[A, R]` environment (a type-level projection).
///
/// - **Extension**: phantom-environment helper for generated capability impls.
pub fn[A, R] With::deps(self : With[A, R]) -> A = "%identity"

///|
/// The outer part of a `With[A, R]` environment (a type-level projection).
///
/// - **Extension**: phantom-environment helper for generated capability impls.
pub fn[A, R] With::outer(self : With[A, R]) -> R = "%identity"

///|
/// Read the composed `With[A, R]` environment handle inside a provider dependency Effect.
///
/// - **Extension**: typed `With[A, R]` accessor over `@Effect.context`.
pub fn[A, R] with_env() -> @Effect.Effect[
  With[A, R],
  @Effect.NoError,
  With[A, R],
] {
  @Effect.context().map(fn(ctx) { @ffi.js(ctx).cast() })
}

///|
pub impl HasStack for StackServices with fn stack_cap(self) {
  capability(self)
}

///|
pub impl[P] HasStack for StackEnv[P] with fn stack_cap(self) {
  capability(self)
}

///|
pub impl[A, R : HasStack] HasStack for With[A, R] with fn stack_cap(self) {
  HasStack::stack_cap(self.outer())
}

///|
pub impl HasStage for StackServices with fn stage_cap(self) {
  capability(self)
}

///|
pub impl[P] HasStage for StackEnv[P] with fn stage_cap(self) {
  capability(self)
}

///|
pub impl[A, R : HasStage] HasStage for With[A, R] with fn stage_cap(self) {
  HasStage::stage_cap(self.outer())
}

///|
pub impl @Effect.HasScope for StackServices with fn scope_cap(self) {
  capability(self)
}

///|
pub impl[P] @Effect.HasScope for StackEnv[P] with fn scope_cap(self) {
  capability(self)
}

///|
pub impl[A, R : @Effect.HasScope] @Effect.HasScope for With[A, R] with fn scope_cap(
  self,
) {
  @Effect.HasScope::scope_cap(self.outer())
}

///|
pub impl @FileSystem.HasFileSystem for StackServices with fn file_system_cap(
  self,
) {
  capability(self)
}

///|
pub impl[P] @FileSystem.HasFileSystem for StackEnv[P] with fn file_system_cap(
  self,
) {
  capability(self)
}

///|
pub impl[A, R : @FileSystem.HasFileSystem] @FileSystem.HasFileSystem for With[
  A,
  R,
] with fn file_system_cap(self) {
  @FileSystem.HasFileSystem::file_system_cap(self.outer())
}

///|
pub impl @Crypto.HasDigest for StackServices with fn digest_cap(self) {
  capability(self)
}

///|
pub impl[P] @Crypto.HasDigest for StackEnv[P] with fn digest_cap(self) {
  capability(self)
}

///|
pub impl[A, R : @Crypto.HasDigest] @Crypto.HasDigest for With[A, R] with fn digest_cap(
  self,
) {
  @Crypto.HasDigest::digest_cap(self.outer())
}

///|
pub impl @Crypto.HasSecureRandom for StackServices with fn secure_random_cap(
  self,
) {
  capability(self)
}

///|
pub impl[P] @Crypto.HasSecureRandom for StackEnv[P] with fn secure_random_cap(
  self,
) {
  capability(self)
}

///|
pub impl[A, R : @Crypto.HasSecureRandom] @Crypto.HasSecureRandom for With[A, R] with fn secure_random_cap(
  self,
) {
  @Crypto.HasSecureRandom::secure_random_cap(self.outer())
}

///|
pub impl @Path.HasPath for StackServices with fn path_cap(self) {
  capability(self)
}

///|
pub impl[P] @Path.HasPath for StackEnv[P] with fn path_cap(self) {
  capability(self)
}

///|
pub impl[A, R : @Path.HasPath] @Path.HasPath for With[A, R] with fn path_cap(
  self,
) {
  @Path.HasPath::path_cap(self.outer())
}

///|
pub impl HasAlchemyContext for StackServices with fn alchemy_context_cap(self) {
  capability(self)
}

///|
pub impl[P] HasAlchemyContext for StackEnv[P] with fn alchemy_context_cap(self) {
  capability(self)
}

///|
pub impl[A, R : HasAlchemyContext] HasAlchemyContext for With[A, R] with fn alchemy_context_cap(
  self,
) {
  HasAlchemyContext::alchemy_context_cap(self.outer())
}

///|
pub impl @Http.HasHttpClient for StackServices with fn http_client_cap(self) {
  capability(self)
}

///|
pub impl[P] @Http.HasHttpClient for StackEnv[P] with fn http_client_cap(self) {
  capability(self)
}

///|
pub impl[A, R : @Http.HasHttpClient] @Http.HasHttpClient for With[A, R] with fn http_client_cap(
  self,
) {
  @Http.HasHttpClient::http_client_cap(self.outer())
}

///|
pub impl @Process.HasChildProcessSpawner for StackServices with fn child_process_spawner_cap(
  self,
) {
  capability(self)
}

///|
pub impl[P] @Process.HasChildProcessSpawner for StackEnv[P] with fn child_process_spawner_cap(
  self,
) {
  capability(self)
}

///|
pub impl[A, R : @Process.HasChildProcessSpawner] @Process.HasChildProcessSpawner for With[
  A,
  R,
] with fn child_process_spawner_cap(self) {
  @Process.HasChildProcessSpawner::child_process_spawner_cap(self.outer())
}

///|
pub impl @Auth.HasAuthProviders for StackServices with fn auth_providers_cap(
  self,
) {
  capability(self)
}

///|
pub impl[P] @Auth.HasAuthProviders for StackEnv[P] with fn auth_providers_cap(
  self,
) {
  capability(self)
}

///|
pub impl[A, R : @Auth.HasAuthProviders] @Auth.HasAuthProviders for With[A, R] with fn auth_providers_cap(
  self,
) {
  @Auth.HasAuthProviders::auth_providers_cap(self.outer())
}

///|
pub impl @Auth.HasProfileStore for StackServices with fn profile_store_cap(self) {
  capability(self)
}

///|
pub impl[P] @Auth.HasProfileStore for StackEnv[P] with fn profile_store_cap(
  self,
) {
  capability(self)
}

///|
pub impl[A, R : @Auth.HasProfileStore] @Auth.HasProfileStore for With[A, R] with fn profile_store_cap(
  self,
) {
  @Auth.HasProfileStore::profile_store_cap(self.outer())
}

///|
pub impl HasArtifacts for StackServices with fn artifacts_cap(self) {
  capability(self)
}

///|
pub impl[P] HasArtifacts for StackEnv[P] with fn artifacts_cap(self) {
  capability(self)
}

///|
pub impl[A, R : HasArtifacts] HasArtifacts for With[A, R] with fn artifacts_cap(
  self,
) {
  HasArtifacts::artifacts_cap(self.outer())
}

///|
pub impl @Auth.HasCredentialsStore for StackServices with fn credentials_store_cap(
  self,
) {
  capability(self)
}

///|
pub impl[P] @Auth.HasCredentialsStore for StackEnv[P] with fn credentials_store_cap(
  self,
) {
  capability(self)
}

///|
pub impl[A, R : @Auth.HasCredentialsStore] @Auth.HasCredentialsStore for With[
  A,
  R,
] with fn credentials_store_cap(self) {
  @Auth.HasCredentialsStore::credentials_store_cap(self.outer())
}

///|
pub impl HasInteraction for StackServices with fn interaction_cap(self) {
  capability(self)
}

///|
pub impl[P] HasInteraction for StackEnv[P] with fn interaction_cap(self) {
  capability(self)
}

///|
pub impl[A, R : HasInteraction] HasInteraction for With[A, R] with fn interaction_cap(
  self,
) {
  HasInteraction::interaction_cap(self.outer())
}

///|
/// Feed a dependency layer into a provider layer (`Layer.provide(provider, deps)`): `deps`
/// supplies the provider-family services (`A`) and both layers draw the remaining stack services
/// from `RIn`. Provider layers cannot fail (upstream `Layer<Provider<_>, never, _>`), so the
/// result fails like `deps`.
///
/// ```mbt nocheck
/// // bucket_provider needs CloudflareEnvironment + Credentials, which StackServices lacks.
/// let r2 = @Alchemy.provide_deps(
///   @Cloudflare.bucket_provider(),
///   @Cloudflare.cloudflare_api_live(),
/// ) // Layer[Provided[ProviderOf[R2Bucket]], AlchemyError, StackServices]
/// ```
///
/// - **Upstream**: `effect/Layer.provide`
pub fn[ROut, A, E, RIn] provide_deps(
  provider : @Effect.Layer[ROut, @Effect.NoError, With[A, RIn]],
  deps : @Effect.Layer[A, E, RIn],
) -> @Effect.Layer[ROut, E, RIn] {
  let self_ : @Effect.Layer[ROut, E, A] = @Effect.unsafe_layer_from_js(provider)
  self_.provide(deps)
}
