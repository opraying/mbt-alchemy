# opraying/alchemy

Alchemy for MoonBit. MoonBit compiles to JavaScript. A stack, a resource, or an output is the Alchemy object itself, typed with `Effect` from `opraying/effect`. There is no second runtime.

`@alchemy.run/sigil` is not bound. The core can build a neutral bundle that does not import Node or Bun.

## Scripts

`./scripts/alchemy-build.sh` is the entry point: `setup`, `generate`, `check`, and `test`. `./scripts/ci.sh` is the full gate. `./scripts/new-app.sh` scaffolds an example. Commands and invariants are in `AGENTS.md`.

## Design

The binding follows [Alchemy](https://alchemy.run): infrastructure described as Effects. Providers are generated from the published `@alchemy.run/*` packages. The stack, engine, state, and secrets are hand-written so a program can plan and apply without a generated provider. The upstream pin lives in the repository `package.json`.

## Example

`examples/app` defines a resource class, a provider, and a stack. The provider's `reconcile` returns the outputs later stages read:

```moonbit
let kv_cls : @Alchemy.ResourceClass[Json] = @Alchemy.ResourceClass::make("Core.KV")
let provider = @Alchemy.ProviderTag::succeed_json(
  kv_cls,
  reconcile=fn(input) {
    @Effect.succeed(Json::object({
      "endpoint": Json::string("https://kv.internal/" + input.id()),
    }))
  },
  delete=fn(_) { @Effect.succeed(()) },
)
```

`examples/cloud-stack` uses real providers. `examples/combinators` covers names, retention, and outputs. `examples/module` is the TypeScript consumer of the emitted `.d.ts`.

## What is included

The core is `Alchemy`, `Engine`, `State`, `Secrets`, `Auth`, `Bundle`, `Command`, and `Dns`. Generated packages cover the cloud providers. A resource prop accepts either a literal or an `Output`, and an `Output` resolves to the MoonBit value, not the JavaScript one.

## License

Apache-2.0. Copyright the opraying contributors.
