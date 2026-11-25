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

## Quick Start

```bash
./scripts/alchemy-build.sh setup
./scripts/alchemy-build.sh check
./scripts/alchemy-build.sh test
./scripts/alchemy-build.sh example
```

See [`AGENTS.md`](AGENTS.md), [`BUILD.md`](BUILD.md), and [`scripts/TRANSLATOR.md`](scripts/TRANSLATOR.md) for invariants, forced recipes, and codegen contracts.
