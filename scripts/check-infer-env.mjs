#!/usr/bin/env node
// Self-test of scripts/infer-env.mjs: run it on tests/infer-env/input.mbt (a
// package made of the inference prelude + the input) and compare with
// tests/infer-env/expected.mbt.
//
//   --update   rewrite expected.mbt from the current output
import { spawnSync } from "node:child_process"
import { mkdirSync, readFileSync, rmSync, writeFileSync } from "node:fs"
import { join } from "node:path"

const dir = "tests/infer-env"
const gen = join(dir, "_gen", "fixture")
const prelude = readFileSync("tests/inference/prelude.mbt", "utf8")
const update = process.argv.includes("--update")
if (process.env.HOME) process.env.PATH = `${process.env.HOME}/.moon/bin:/opt/homebrew/bin:${process.env.PATH ?? ""}`

rmSync(join(dir, "_gen"), { recursive: true, force: true })
let ok = false
try {
  mkdirSync(gen, { recursive: true })
  writeFileSync(
    join(gen, "moon.pkg"),
    'import {\n  "opraying/effect/Effect",\n  "opraying/alchemy/Alchemy",\n  "opraying/alchemy/State",\n  "opraying/alchemy/Secrets",\n}\n\nsupported_targets = "js"\n\nwarnings = "-unused_value-unused_constructor-unused_field-unused_type_declaration-missing_priv-struct_never_constructed-unused_package"\n',
  )
  writeFileSync(join(gen, "prelude.mbt"), prelude)
  writeFileSync(join(gen, "main.mbt"), readFileSync(join(dir, "input.mbt"), "utf8"))
  const run = spawnSync("node", ["scripts/infer-env.mjs", "--prune", "--structs", gen], { encoding: "utf8" })
  process.stdout.write((run.stdout ?? "").replaceAll(process.cwd() + "/", ""))
  process.stderr.write(run.stderr ?? "")
  const actual = readFileSync(join(gen, "main.mbt"), "utf8")
  const check = spawnSync("moon", ["check", gen, "--target", "js", "--deny-warn"], { encoding: "utf8" })
  if (run.status !== 0) console.log("check-infer-env: infer-env tool failed")
  else if (check.status !== 0) console.log("check-infer-env: result does not check:\n" + check.stdout + check.stderr)
  else if (update) {
    writeFileSync(join(dir, "expected.mbt"), actual)
    console.log("check-infer-env: expected.mbt updated")
    ok = true
  } else if (actual !== readFileSync(join(dir, "expected.mbt"), "utf8")) {
    console.log("check-infer-env: output differs from tests/infer-env/expected.mbt:\n" + actual)
  } else {
    console.log("check-infer-env: bounds written as expected, and result checks cleanly")
    ok = true
  }
} finally {
  if (!process.env.KEEP_GEN) rmSync(join(dir, "_gen"), { recursive: true, force: true })
}
process.exit(ok ? 0 : 1)
