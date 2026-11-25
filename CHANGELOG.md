# Changelog

## 0.1.0

- Initial release of `opraying/alchemy`:
  - 12 handwritten core foundation packages (`internal/ffi`, `Alchemy`, `Async`, `Auth`, `Bundle`, `Command`, `Dns`, `Engine`, `Interop`, `Secrets`, `State`, `Util`) built directly on `opraying/effect@0.3.10`.
  - 56 sharded `tsrs`-generated packages covering all 37 published `@alchemy.run/*` packages (excluding `@alchemy.run/sigil`): 2,566 resource declarations, 3,660 capability bindings, and 42,937 MoonBit bindings with 0 extern ABI violations.
  - `gen-resource.mjs`, `gen-schema.mjs`, `gen-service.mjs`, `gen-dts.mjs`, `infer-env.mjs`, neutral IIFE `check-bundle.mjs`, type-inference matrix, and full SDK tarball packaging/verification.
