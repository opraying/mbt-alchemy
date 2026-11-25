#!/usr/bin/env node
// Automated Alchemy v2 (`alchemy/*` + 37 `@alchemy.run/*` packages) <-> MoonBit (`opraying/alchemy`)
// parity, provenance documentation, path hygiene, and ratchet gate.
//
// Usage:
//   node scripts/check-parity.mjs [--check] [--json] [--markdown <file.md>]
import { existsSync, readdirSync, readFileSync, writeFileSync } from "node:fs"
import { join } from "node:path"
import { ALL_MBT_PACKAGES, GENERATED_PACKAGE_SPECS, HANDWRITTEN_PACKAGES } from "./alchemy-manifest.mjs"

const argv = process.argv.slice(2)
const checkMode = argv.includes("--check")
const jsonMode = argv.includes("--json")
const mdIdx = argv.indexOf("--markdown")
const mdOut = mdIdx >= 0 ? argv[mdIdx + 1] : undefined

const CORE_MODULE_MAP = {
  "alchemy": "Alchemy",
  "alchemy/Action": "Alchemy",
  "alchemy/AdoptPolicy": "Alchemy",
  "alchemy/AlchemyContext": "Alchemy",
  "alchemy/Artifacts": "Alchemy",
  "alchemy/Auth": "Auth",
  "alchemy/Binding": "Alchemy",
  "alchemy/Bundle": "Bundle",
  "alchemy/Command": "Command",
  "alchemy/Destroy": "Engine",
  "alchemy/Deploy": "Engine",
  "alchemy/Diff": "Alchemy",
  "alchemy/DNS": "Dns",
  "alchemy/Drift": "Engine",
  "alchemy/Errors": "Alchemy",
  "alchemy/EvalStack": "Alchemy",
  "alchemy/Events": "Alchemy",
  "alchemy/Input": "Alchemy",
  "alchemy/Namespace": "Alchemy",
  "alchemy/Output": "Alchemy",
  "alchemy/PhysicalName": "Alchemy",
  "alchemy/Plan": "Engine",
  "alchemy/Apply": "Engine",
  "alchemy/Provider": "Alchemy",
  "alchemy/ProviderMode": "Alchemy",
  "alchemy/Ref": "Alchemy",
  "alchemy/RemovalPolicy": "Alchemy",
  "alchemy/Rename": "Alchemy",
  "alchemy/Report": "Engine",
  "alchemy/Resource": "Alchemy",
  "alchemy/ResourceContext": "Alchemy",
  "alchemy/Secrets": "Secrets",
  "alchemy/Self": "Alchemy",
  "alchemy/Stack": "Alchemy",
  "alchemy/Stage": "Alchemy",
  "alchemy/State": "State",
  "alchemy/Util": "Util",
  // Runtime platform backends intentionally deferred to lazy/effect layers or stdlib:
  "alchemy/Agent": "out_of_scope_cli",
  "alchemy/Alchemist": "out_of_scope_cli",
  "alchemy/Bootstrap": "out_of_scope_cli",
  "alchemy/CLI": "out_of_scope_cli",
  "alchemy/Cli": "out_of_scope_cli",
  "alchemy/Config": "Alchemy",
  "alchemy/Dev": "Engine",
  "alchemy/ExecutionContext": "Alchemy",
  "alchemy/Git": "Git",
  "alchemy/Http": "out_of_scope_cli",
  "alchemy/Json": "moonbitlang/core/json",
  "alchemy/Phase": "Engine",
  "alchemy/Platform": "Util",
  "alchemy/Runtime/Bootstrap": "out_of_scope_cli",
  "alchemy/Runtime/ManagedHttpShutdown": "out_of_scope_cli",
  "alchemy/Schema": "opraying/effect/Schema",
  "alchemy/Server": "out_of_scope_cli",
  "alchemy/Test": "Test",
  "alchemy/bin/alchemy.js": "excluded",
  "alchemy/bin/exec.js": "excluded",
  "alchemy/tsconfig.json": "excluded",
  "alchemy/zod": "excluded",
}

const MIN_BOUND_RESOURCES = 2000
const MIN_BOUND_BINDINGS = 3000
const MIN_TOTAL_DECLS = 22000

const ir = existsSync("_build/tsrs-ir.json") ? JSON.parse(readFileSync("_build/tsrs-ir.json", "utf8")) : { packages: {} }

// Discover all @alchemy.run/* installed packages
const scopeDir = "node_modules/@alchemy.run"
const installedAtPkgs = existsSync(scopeDir)
  ? readdirSync(scopeDir, { withFileTypes: true }).filter((d) => d.isDirectory() || d.isSymbolicLink()).map((d) => `@alchemy.run/${d.name}`).sort()
  : []
const mappedNpmPkgs = new Set(GENERATED_PACKAGE_SPECS.map((s) => s.npmPkg))
const unmappedAtPkgs = installedAtPkgs.filter((p) => p !== "@alchemy.run/sigil" && !mappedNpmPkgs.has(p))

// Audit core `alchemy/*` package exports
const corePj = JSON.parse(readFileSync("node_modules/alchemy/package.json", "utf8"))
const unmappedCore = []
for (const expKey of Object.keys(corePj.exports ?? {})) {
  if (expKey.includes("*") || expKey === "./package.json") continue
  const spec = expKey === "." ? "alchemy" : `alchemy/${expKey.replace(/^\.\//, "")}`
  if (!CORE_MODULE_MAP[spec] && !spec.startsWith("alchemy/State/") && !spec.startsWith("alchemy/Auth/") && !spec.startsWith("alchemy/Secrets/") && !spec.startsWith("alchemy/Command/") && !spec.startsWith("alchemy/Bundle/") && !spec.startsWith("alchemy/DNS/") && !spec.startsWith("alchemy/Util/")) {
    unmappedCore.push(spec)
  }
}

// Audit documentation tags + machine-local paths across handwritten & generated packages
const undocumented = []
const pathLeaks = []
for (const pkg of HANDWRITTEN_PACKAGES) {
  if (pkg === "internal/ffi" || !existsSync(pkg)) continue
  for (const f of readdirSync(pkg).filter((n) => n.endsWith(".mbt") && !n.endsWith("_test.mbt"))) {
    const p = join(pkg, f)
    const src = readFileSync(p, "utf8")
    const lines = src.split("\n")
    for (let i = 0; i < lines.length; i++) {
      if (/\/Users\/|\/home\//.test(lines[i])) {
        pathLeaks.push({ file: p, line: i + 1 })
      }
      const fm = /^pub(?:\s+async)?\s+fn(?:\[[^\]]*\])?\s+(\S+)\s*\(/.exec(lines[i])
      if (fm) {
        let j = i - 1
        let doc = ""
        while (j >= 0 && (lines[j].startsWith("///") || lines[j].startsWith("#"))) {
          doc = lines[j] + "\n" + doc
          j--
        }
        if (!/\*\*(?:Upstream|Extension)\*\*:/.test(doc)) {
          undocumented.push({ pkg, file: f, fn: fm[1], line: i + 1 })
        }
      }
    }
  }
}

let boundResources = 0
let boundBindings = 0
let totalGeneratedDecls = 0
const perPkgSummary = []
for (const spec of GENERATED_PACKAGE_SPECS) {
  const pkgData = ir.packages?.[spec.mbtPkg]
  let res = 0
  let bind = 0
  let decls = 0
  for (const m of pkgData?.modules ?? []) {
    for (const d of m.decls ?? []) {
      decls++
      if (d.kind === "resource") res++
      else if (d.kind === "binding") bind++
    }
  }
  boundResources += res
  boundBindings += bind
  totalGeneratedDecls += decls
  perPkgSummary.push({ mbtPkg: spec.mbtPkg, npmPkg: spec.npmPkg, res, bind, decls })
}

const report = {
  installedAtPkgs: installedAtPkgs.length,
  mappedGeneratedPkgs: GENERATED_PACKAGE_SPECS.length,
  totalMbtPkgs: ALL_MBT_PACKAGES.length + 1,
  unmappedAtPkgs,
  unmappedCore,
  undocumented,
  pathLeaks,
  boundResources,
  boundBindings,
  totalGeneratedDecls,
  perPkgSummary,
}

if (mdOut) {
  const md = [
    "# mbt-alchemy API Parity Report",
    "",
    `- Generated MoonBit packages: ${GENERATED_PACKAGE_SPECS.length} (total ${ALL_MBT_PACKAGES.length + 1} including 12 core packages)`,
    `- Installed \`@alchemy.run/*\`: ${installedAtPkgs.length} (${unmappedAtPkgs.length} unmapped; \`@alchemy.run/sigil\` excluded)`,
    `- Bound resources: ${boundResources} (ratchet >= ${MIN_BOUND_RESOURCES})`,
    `- Bound bindings: ${boundBindings} (ratchet >= ${MIN_BOUND_BINDINGS})`,
    `- Total IR declarations: ${totalGeneratedDecls} (ratchet >= ${MIN_TOTAL_DECLS})`,
    "",
    "| Package | NPM Package | Resources | Bindings | IR Decls |",
    "| --- | --- | ---: | ---: | ---: |",
    ...perPkgSummary.map((r) => `| \`${r.mbtPkg}\` | \`${r.npmPkg}\` | ${r.res} | ${r.bind} | ${r.decls} |`),
    "",
  ].join("\n")
  writeFileSync(mdOut, md)
}

if (jsonMode) {
  console.log(JSON.stringify(report, null, 2))
} else {
  console.log(
    `parity: ${unmappedAtPkgs.length} unmapped @alchemy.run/*, ${unmappedCore.length} unmapped alchemy/*, ${undocumented.length} undocumented core pub fn, ${pathLeaks.length} path leaks, resources=${boundResources}, bindings=${boundBindings}, irDecls=${totalGeneratedDecls}`,
  )
}

if (checkMode) {
  let fail = false
  if (unmappedAtPkgs.length > 0) {
    console.error("parity FAIL: unmapped @alchemy.run/*:", unmappedAtPkgs)
    fail = true
  }
  if (unmappedCore.length > 0) {
    console.error("parity FAIL: unmapped alchemy/* modules:", unmappedCore)
    fail = true
  }
  if (undocumented.length > 0) {
    console.error("parity FAIL: undocumented core functions:", undocumented.slice(0, 15))
    fail = true
  }
  if (pathLeaks.length > 0) {
    console.error("parity FAIL: path leaks:", pathLeaks.slice(0, 10))
    fail = true
  }
  if (boundResources < MIN_BOUND_RESOURCES || boundBindings < MIN_BOUND_BINDINGS || totalGeneratedDecls < MIN_TOTAL_DECLS) {
    console.error("parity FAIL: generated surface ratchet regressed")
    fail = true
  }
  if (fail) process.exit(1)
}
