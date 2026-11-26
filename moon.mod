// Typed MoonBit Infrastructure-as-Effects SDK over Alchemy v2 (`alchemy` + `@alchemy.run/*`)
// and `opraying/effect` (`Effect[A, E, R]`, `Layer`, `ServiceTag`, `Schema`).
// MoonBit compiles to JS; the runtime is npm `alchemy` + `effect` (v4).

name = "opraying/alchemy"

version = "0.3.1"

repository = "https://github.com/opraying/mbt-alchemy"

readme = "README.md"

license = "Apache-2.0"

keywords = [
  "alchemy",
  "effect",
  "iac",
  "cloud",
  "typescript",
  "js",
  "ffi",
  "moonbit",
]

preferred_target = "js"

supported_targets = "js"

description = "Alchemy (Infrastructure-as-Effects) for MoonBit: typed resources, providers, bindings, stacks, and cloud providers over opraying/effect"

import {
  "opraying/effect@0.3.10",
  "moonbitlang/async@0.22.10",
}
