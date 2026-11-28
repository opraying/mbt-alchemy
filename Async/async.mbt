/// - **Overlay**: Thin typed async/Effect bridge delegating directly to `opraying/effect/Async`.

///|
/// Await an effect from a `moonbitlang/core/async` task (`async fn main`, an
/// `async test`, a task group): `effect |> @Async.wait`.
///
/// - **Upstream**: `effect/Effect.runPromiseExit`
pub async fn[A, E : Error] wait(
  effect : @Effect.Effect[A, E, @Effect.NoEnv],
) -> A {
  @effect_async.wait(effect)
}

///|
/// Turn a `moonbitlang/core/async` computation into an effect. Interrupting the
/// fiber cancels the task.
///
/// - **Upstream**: `effect/Effect.promise`
pub fn[A, R] from_async(f : async () -> A) -> @Effect.Effect[A, Error, R] {
  @effect_async.from_async(f)
}

///|
/// Bridge a `moonbitlang/core/async` computation into an `Effect[A, E, R]` with a typed domain error `E`.
///
/// - **Extension**: MoonBit typed async bridge in `opraying/alchemy/Async`.
pub fn[A, E, R] from_async_map(
  f : async () -> A,
  map_error : (Error) -> E,
) -> @Effect.Effect[A, E, R] {
  @effect_async.from_async_map(f, map_error)
}

///|
/// Build the layer of a `ManagedRuntime` now.
///
/// - **Extension**: MoonBit idiomatic API helper in `opraying/alchemy/Async`.
pub async fn[R, ER : Error] ready(
  managed : @Effect.ManagedRuntime[R, ER],
) -> @Effect.Runtime[R] {
  @effect_async.ready(managed)
}

///|
/// Await an effect on a built runtime: `effect |> @Async.wait_on(runtime)`.
///
/// - **Extension**: MoonBit idiomatic API helper in `opraying/alchemy/Async`.
pub async fn[A, E : Error, R] wait_on(
  effect : @Effect.Effect[A, E, R],
  runtime : @Effect.Runtime[R],
) -> A {
  @effect_async.wait_on(effect, runtime)
}

///|
/// Dispose a `ManagedRuntime`, running every finalizer it created.
///
/// - **Upstream**: `effect/ManagedRuntime.dispose`
pub async fn[R, ER] dispose(managed : @Effect.ManagedRuntime[R, ER]) -> Unit {
  @effect_async.dispose(managed)
}
