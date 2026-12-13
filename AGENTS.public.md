# opraying/alchemy — Consumer Guide

## Architecture

`opraying/alchemy` wraps Alchemy v2 (`alchemy` and `@alchemy.run/*`) on top of `opraying/effect` (`js` target). `ConfiguredStack[A]`, `Resource[A]`, and `Output[A, Req]` hold the underlying Alchemy JS objects with MoonBit phantom type parameters, while `Engine`, `State`, `Secrets`, `Auth`, `Bundle`, `Command`, and `Dns` supply core lifecycle services and 56 provider packages supply cloud resources.

## Packages

- Core (11): `Alchemy` (`ResourceClass`, `ProviderTag`, `ConfiguredStack`, `Output`), `Engine` (`apply`, `deploy`, `destroy`, `drift_*`), `State` (`in_memory`, `local_state`, `state_service`), `Secrets`, `Auth`, `Bundle`, `Command`, `Dns`, `Async`, `Interop`, `Util`
- Cloud & Service Providers (56): `Aws*` (10), `Cloudflare*` (6), `Gcp*` (7), compute/containers (`Daytona`, `Docker`, `E2b`, `Floci`, `Fly`, `Hetzner`, `Kubernetes`, `Modal`, `Railway`, `Rivet`), databases (`Drizzle`, `Neon`, `Planetscale`, `Prisma`, `Redis`, `Sql`, `Turso`), tooling/auth/DNS/payments (`Acme`, `Archil`, `Axiom`, `BetterAuth`, `Domain`, `Doppler`, `Git`, `GitHub`, `Infisical`, `NodeUtils`, `Pkg`, `Stripe`), and `Boat`, `EffectCluster`, `FrontendFrameworks`, `Test`

## Common Usage Patterns

```moonbit
// 1. Define a resource, compose outputs, and build a ConfiguredStack
let kv_cls : @Alchemy.ResourceClass[Json] = @Alchemy.ResourceClass::make("Core.KV")
let stack_prog = @Alchemy.namespace_push(
  "edge",
  @Alchemy.retain(
    @Alchemy.renamed_id(kv_cls.create_json("sessions", Json::object({})), "old-sessions"),
  ).map(fn(res) {
    let endpoint : @Alchemy.Output[String, @Effect.NoEnv] = @Alchemy.Output::of(res).prop("endpoint")
    endpoint.map(fn(u) { u + "/v1" })
  }),
)
let stack = @Alchemy.ConfiguredStack::create(
  "my-app",
  providers=provider,
  state=@State.in_memory(),
  stack_prog,
)

// 2. Work directly with State::in_memory and Output::literal
let out = @Alchemy.Output::literal("edge/sessions").map(fn(fqn) { fqn + ":ready" })
```

## Consumer Invariants & Pitfalls

- **`Output[A, Req]` holds MoonBit `A`**: Compose outputs via `Output::map`, `Output::flat_map`, `Output::all`, `Output::concat`, or `Output::prop` instead of casting raw JS properties.
- **Keep `Async` at the entrypoint**: Only `opraying/alchemy/Async` bridges to MoonBit `async` (`wait`, `from_async`); compose resources, providers, and `Engine` plans purely with `Effect`.
- **Install matching `@alchemy.run/*` npm packages**: Core packages work with just `alchemy` + `effect` (and `State::in_memory` stays neutral-bundle pure), whereas provider packages dynamically import their corresponding `@alchemy.run/*` package.
- **Handle `AlchemyError` explicitly**: Runtime failures from provider reconcile/apply/state operations decode into `AlchemyError` / `EngineError` / `StateStoreError`.
