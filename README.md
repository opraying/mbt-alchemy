# mbt-alchemy (`opraying/alchemy`)

MoonBit (`v0.10.22+`, `--target js`) Infrastructure-as-Effects (IaE) bindings for **Alchemy v2** (`alchemy@2.0.0-beta.87`) and all **37 published `@alchemy.run/*` provider packages** (excluding native `@alchemy.run/sigil`), built directly on [`opraying/effect`](../mbt-effect).

MoonBit compiles directly to JavaScript without a duplicate IaE runtime or generated `.ts`/`.js` glue: `@Alchemy.Output`, `@Alchemy.Resource`, `@Alchemy.ProviderTag`, `@Alchemy.ConfiguredStack`, `@State.State`, and `@Engine.*` operate directly on the JS Alchemy v2 / Effect v4 objects with phantom types and sound JS ABI marshaling.

## Architecture Overview

- **Direct `opraying/effect` Dependency**: Reuses `@Effect.Effect[A, E, R]`, `@Effect.Layer[ROut, E, RIn]`, `@Effect.Provided[S]`, `@Effect.ServiceTag`, `@Effect.UpstreamReference`, and `@Effect.Layer::unsafe_from_promise`.
- **Neutral / Hermes IIFE Purity**: Core `Alchemy` and `@State.in_memory()` carry zero static `node:*`, `bun:*`, or `@alchemy.run/sigil` imports. Host-bound subsystems (`PhysicalName`, `@State.local_state()`, `Auth`, `Util::platform_services`) and all 56 provider packages load lazily via dynamic `import(...)`.
- **68 Packages Total**:
  - **12 Core Foundation Packages**: `internal/ffi`, `Alchemy`, `Async`, `Auth`, `Bundle`, `Command`, `Dns`, `Engine`, `Interop`, `Secrets`, `State`, `Util`
  - **5 Sharded `@alchemy.run/cloudflare` Packages**: `Cloudflare`, `CloudflareSecurity`, `CloudflareNetwork`, `CloudflareMedia`, `CloudflarePlatform`
  - **10 Sharded `@alchemy.run/aws` Packages**: `Aws`, `AwsCompute`, `AwsStorage`, `AwsDatabase`, `AwsNetwork`, `AwsSecurity`, `AwsMessaging`, `AwsAi`, `AwsAnalytics`, `AwsDevops`
  - **7 Sharded `@alchemy.run/gcp` Packages**: `Gcp`, `GcpCompute`, `GcpStorage`, `GcpNetwork`, `GcpSecurity`, `GcpAi`, `GcpPlatform`
  - **34 Standalone `@alchemy.run/*` Packages**: `Acme`, `Archil`, `Axiom`, `BetterAuth`, `Boat`, `CloudflareRuntime`, `Daytona`, `Docker`, `Domain`, `Doppler`, `Drizzle`, `E2b`, `EffectCluster`, `Floci`, `Fly`, `FrontendFrameworks`, `Git`, `GitHub`, `Hetzner`, `Infisical`, `Kubernetes`, `Modal`, `Neon`, `NodeUtils`, `Pkg`, `Planetscale`, `Prisma`, `Railway`, `Redis`, `Rivet`, `Sql`, `Stripe`, `Test`, `Turso`

## Typed resources and Outputs

Every resource prop is an upstream `Input<T>`: pass a literal or another resource's `Output`.

```mbt nocheck
let primary = @Cloudflare.r2_bucket("primary", name="acme-assets").bind(g)
let backup = @Aws.s3_bucket(
  "backup",
  bucket_name=primary.bucket_name().map(fn(n) { n + "-backup" }), // Output[String, _]
  force_destroy=true,
).bind(g)
```

Literal unions (`storage_class`, `location_hint`, …) are `String` with the allowed values in the doc; optional attributes are `Output[String?, _]` / `Output[Bool?, _]` / `Output[Double?, _]`; structured attributes are `Output[Json, _]` holding real MoonBit `Json`. Function results are decoded (`String`, `Bool`, `Double`, `Array[String]`, `Unit`, …) and upstream failures arrive as `@Alchemy.AlchemyError`.

## Typed environments

Each resource, provider layer and effect states what it needs as a trait bound, and a stack checks it at compile time:

```mbt nocheck
// Written once against the capability; runs in any environment that proves it.
fn[R : @Cloudflare.HasProviders] app() -> @Effect.Effect[String, @Effect.NoError, R] {
  @Cloudflare.r2_bucket("assets", name="acme-assets").map(fn(b) { b.fqn() })
}

let stack = @Alchemy.ConfiguredStack::create(
  "web",
  providers=@Cloudflare.providers(), // Layer[@Cloudflare.Providers, _, StackServices]
  state=@State.in_memory(),
  app(),                             // checked in StackEnv[@Cloudflare.Providers]
)
```

- `providers=@Aws.providers()` with the same program fails with `Type StackEnv[@Aws.Providers] does not implement trait @Cloudflare.HasProviders`.
- A single provider layer (`@Cloudflare.r2_bucket_provider()`) needs `Credentials` and `CloudflareEnvironment`; close it with `@Alchemy.provide_deps(provider, @Cloudflare.cloudflare_api_live())` or use the bundle.
- A stack spanning provider families names its environment: `struct MultiCloud {}` plus one `impl @Cloudflare.HasProviders for MultiCloud with fn cloudflare_providers_cap(self) { @Alchemy.capability(self) }` per family (see `examples/cloud-stack`). MoonBit has no union types or overlapping impls, so this combination cannot be generic.
- Requirements with no MoonBit capability (runtime-side `WorkerEnvironment`, `Provider<WebsiteServer>`, free upstream generics) are left unbounded and marked `- **Environment**: unchecked` in the doc.

## Quick Start

```bash
./scripts/alchemy-build.sh setup
./scripts/alchemy-build.sh generate   # bindings are untracked: required after a fresh clone
./scripts/alchemy-build.sh check
./scripts/alchemy-build.sh test
./scripts/alchemy-build.sh example
```

See [`AGENTS.md`](AGENTS.md), [`BUILD.md`](BUILD.md), and [`scripts/TRANSLATOR.md`](scripts/TRANSLATOR.md) for invariants, forced recipes, and codegen contracts.