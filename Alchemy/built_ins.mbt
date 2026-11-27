/// - **Overlay**: Built-in `InstanceId`, `Random`, and `KeyPair` helpers over `alchemy/InstanceId`, `alchemy/Random`, and `alchemy/KeyPair`.

///|
/// Generate a fresh 32-character hex instance id (`alchemy/InstanceId.generateInstanceId`).
///
/// - **Upstream**: `alchemy/InstanceId.generateInstanceId`
pub fn[R] generate_instance_id() -> @Effect.Effect[String, @Effect.NoError, R] {
  @Effect.unsafe_from_js(ffi_generate_instance_id())
}

///|
/// Lazily load the built-in `Alchemy.Random` resource class (`alchemy/Random.Random`).
///
/// - **Upstream**: `alchemy/Random.Random`
pub fn[R] random_resource() -> @Effect.Effect[
  ResourceClass[Json],
  @Effect.NoError,
  R,
] {
  @Effect.unsafe_from_js(@ffi.ffi_promise(ffi_load_random_resource))
}

///|
/// Built-in provider layer for `Alchemy.Random` (`alchemy/Random.RandomProvider`).
///
/// - **Upstream**: `alchemy/Random.RandomProvider`
pub fn[RIn] random_provider() -> @Effect.Layer[
  @Effect.Provided[ProviderOf[Json]],
  @Effect.NoError,
  RIn,
] {
  @Effect.Layer::unsafe_from_promise(ffi_load_random_provider)
}

///|
/// Lazily load the built-in `Alchemy.KeyPair` resource class (`alchemy/KeyPair.KeyPair`).
///
/// - **Upstream**: `alchemy/KeyPair.KeyPair`
pub fn[R] key_pair_resource() -> @Effect.Effect[
  ResourceClass[Json],
  @Effect.NoError,
  R,
] {
  @Effect.unsafe_from_js(@ffi.ffi_promise(ffi_load_key_pair_resource))
}

///|
/// Built-in provider layer for `Alchemy.KeyPair` (`alchemy/KeyPair.KeyPairProvider`).
///
/// - **Upstream**: `alchemy/KeyPair.KeyPairProvider`
pub fn[RIn] key_pair_provider() -> @Effect.Layer[
  @Effect.Provided[ProviderOf[Json]],
  @Effect.NoError,
  RIn,
] {
  @Effect.Layer::unsafe_from_promise(ffi_load_key_pair_provider)
}
