#!/usr/bin/env node
// Neutral / Hermes IIFE bundle purity & bare-VM execution check using rolldown + node:vm.
// Verifies the core `opraying/alchemy` bundle compiles to standalone IIFE JS with zero
// external imports (no static `node:*`, `bun:*`, or `@alchemy.run/sigil` imports)
// and produces the exact expected output inside a minimal 4-global host VM context.
import { rolldown } from "rolldown"
import { readFileSync, statSync } from "node:fs"
import { runInNewContext } from "node:vm"
import { dirname, join } from "node:path"

const entry = process.argv[2]
const outFile = process.argv[3]
const expectedPath = process.argv[4]
if (!entry || !outFile) {
  console.error("usage: check-bundle.mjs <entry.js> <out.js> [expected.txt]")
  process.exit(2)
}

const bundle = await rolldown({
  input: entry,
  platform: "neutral",
  external: (id) => id.startsWith("node:") || id.startsWith("bun:") || id === "@alchemy.run/sigil",
  resolve: {
    mainFields: ["module", "main"],
    conditionNames: ["import", "default"],
  },
  onwarn(warning, warn) {
    if (warning.code === "MISSING_EXPORT" || warning.code === "UNRESOLVED_IMPORT") {
      throw new Error("bundle purity check failed: " + warning.message)
    }
    if (warning.code === "CIRCULAR_DEPENDENCY") return
    warn(warning)
  },
})
const { output } = await bundle.write({
  file: outFile,
  format: "iife",
  codeSplitting: false,
})
await bundle.close()

const chunk = output[0]
const staticExt = chunk.imports.filter(
  (id) => id.startsWith("node:") || id.startsWith("bun:") || id === "@alchemy.run/sigil",
)
if (staticExt.length > 0) {
  throw new Error("forbidden static host imports leaked into neutral IIFE bundle: " + staticExt.join(", "))
}

const code = readFileSync(outFile, "utf8")
const kb = (statSync(outFile).size / 1024).toFixed(1)

if (expectedPath) {
  const expected = readFileSync(expectedPath, "utf8")
  const printed = []
  let timersPending = 0
  const ctx = {
    console: {
      log: (...xs) => printed.push(xs.map(String).join(" ")),
      error: (...xs) => printed.push(xs.map(String).join(" ")),
    },
    setTimeout: (fn, ms, ...args) => {
      timersPending++
      return setTimeout(() => {
        timersPending--
        fn(...args)
      }, ms)
    },
    clearTimeout,
    TextEncoder,
    TextDecoder,
  }
  runInNewContext(code, ctx, { filename: outFile })
  const deadline = Date.now() + 2000
  while (timersPending > 0 && Date.now() < deadline) {
    await new Promise((r) => setTimeout(r, 10))
  }
  await new Promise((r) => setTimeout(r, 20))
  const actual = printed.join("\n") + "\n"
  if (actual !== expected) {
    throw new Error(`bare VM output mismatch:\nexpected:\n${expected}actual:\n${actual}`)
  }
}

console.log(`check-bundle: ${join(dirname(outFile), outFile.split("/").pop())} IIFE ${kb} kB, 0 static node:/bun:/sigil imports${expectedPath ? ", bare-VM ok" : ""}`)
