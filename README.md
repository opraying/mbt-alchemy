# opraying/alchemy

Infrastructure-as-Effects (`alchemy` + `@alchemy.run/*`) for MoonBit (`js` target), built on `opraying/effect`. Stacks, resources, providers, and `Output` values wrap the upstream Alchemy runtime objects directly with typed Effect layers and MoonBit values.

- **Supported targets**: `js`
- **Dependencies**: `opraying/effect` (plus npm `alchemy`, `effect`, and any `@alchemy.run/*` provider packages your stack uses)

## Packages

### Core & Runtime (11)

| Package | Role |
| --- | --- |
| `opraying/alchemy/Alchemy` | `ResourceClass`, `ProviderTag`, `ConfiguredStack`, `Output`, `namespace_push`, `retain`, `renamed_id`, `adopt`, `AlchemyError` |
| `opraying/alchemy/Engine` | Stack planning and execution (`apply`, `deploy`, `destroy`, `describe_plan`, `drift_detect`, `drift_plan`, `drift_repair`, `plan_destroy`) |
| `opraying/alchemy/State` | State stores (`in_memory`, `local_state`, `state_service`, `read_state`, `list_state`, `export_state`, `sync_state`) |
| `opraying/alchemy/Secrets` | Secret sources (`credentials_config`, `dot_env`, `process_env`, `stack_secrets_layer`) |
| `opraying/alchemy/Auth` | Auth profiles and credential stores (`auth_providers_live`, `credentials_store_live`, `profile_store_live`) |
| `opraying/alchemy/Bundle` | Pure-package JS bundling (`build`, `default_pure_packages`, `BundleOutput`, `BundleFile`) |
| `opraying/alchemy/Command` | Local command resources and execution (`build`, `dev`, `exec`, `executor_live`, `providers`) |
| `opraying/alchemy/Dns` | DNS adapter abstraction (`resolve`, `adapter_layer`, `DnsAdapter`, `DnsConfig`, `DnsRecord`) |
| `opraying/alchemy/Async` | MoonBit `async` bridge (`wait`, `wait_on`, `from_async`, `from_async_map`, `ready`, `dispose`) |
| `opraying/alchemy/Interop` | JS/JSON codecs and error tagging (`to_json`, `from_json`, `decode_error`, `is_resource`, `is_output`, `is_action`, `tagged`, `untag`) |
| `opraying/alchemy/Util` | Hashing, JSON normalization, redaction (`sha256`, `md5`, `redact_json`, `stable_stringify`, `platform_services`) |

### Cloud & Service Providers (56)

| Category | Packages |
| --- | --- |
| AWS (10) | `Aws`, `AwsAi`, `AwsAnalytics`, `AwsCompute`, `AwsDatabase`, `AwsDevops`, `AwsMessaging`, `AwsNetwork`, `AwsSecurity`, `AwsStorage` |
| Cloudflare (6) | `Cloudflare`, `CloudflareMedia`, `CloudflareNetwork`, `CloudflarePlatform`, `CloudflareRuntime`, `CloudflareSecurity` |
| GCP (7) | `Gcp`, `GcpAi`, `GcpCompute`, `GcpNetwork`, `GcpPlatform`, `GcpSecurity`, `GcpStorage` |
| Compute, Containers & Hosting (10) | `Daytona`, `Docker`, `E2b`, `Floci`, `Fly`, `Hetzner`, `Kubernetes`, `Modal`, `Railway`, `Rivet` |
| Databases & State (7) | `Drizzle`, `Neon`, `Planetscale`, `Prisma`, `Redis`, `Sql`, `Turso` |
| Auth, Secrets, VCS, DNS, Payments & Tooling (12) | `Acme`, `Archil`, `Axiom`, `BetterAuth`, `Domain`, `Doppler`, `Git`, `GitHub`, `Infisical`, `NodeUtils`, `Pkg`, `Stripe` |
| Frameworks, Cluster & Testing (4) | `Boat`, `EffectCluster`, `FrontendFrameworks`, `Test` |

## Usage

Add `opraying/alchemy` to your `moon.mod` and install npm `alchemy` and `effect` (plus `@alchemy.run/<provider>` packages you import):

```json
{
  "opraying/alchemy": "0.8.2"
}
```

Define a `ResourceClass`, provide a `ProviderTag`, compose resources with `namespace_push` / `retain` / `Output`, and configure a `ConfiguredStack`:

```moonbit
fn main {
  let kv_cls : @Alchemy.ResourceClass[Json] = @Alchemy.ResourceClass::make(
    "Core.KV",
  )
  let provider = @Alchemy.ProviderTag::succeed_json(
    kv_cls,
    reconcile=fn(input) {
      @Effect.succeed(
        Json::object({
          "endpoint": Json::string("https://kv.internal/" + input.id()),
        }),
      )
    },
    delete=fn(_) { @Effect.succeed(()) },
  )
  let stack_prog = @Alchemy.namespace_push(
    "edge",
    @Alchemy.retain(
      kv_cls.create_json(
        "sessions",
        Json::object({ "ttl": Json::number(3600.0) }),
      ),
    ).map(fn(res) { @Alchemy.Output::of(res).prop("endpoint") }),
  )
  let stack = @Alchemy.ConfiguredStack::create(
    "pure-core-app",
    providers=provider,
    state=@State.in_memory(),
    stack_prog,
  )
  println(stack.stack_name())
}
```

### Runtime Notes

- **Target & scope**: `opraying/alchemy` compiles only for `--target js`. `@alchemy.run/sigil` is not bound.
- **Neutral bundle purity**: Core (`Alchemy`, `Engine`, `State::in_memory`) avoids static Node/Bun imports and works in neutral JS bundles.
- **MoonBit `async` boundary**: `Async` is the only package using MoonBit `async`; keep stack/resource definitions in `Effect` and call `@Async.wait` only at the entrypoint.

## Changelog & License

See [CHANGELOG.md](CHANGELOG.md) for release history and [LICENSE](LICENSE) (Apache-2.0). Copyright the opraying contributors.
