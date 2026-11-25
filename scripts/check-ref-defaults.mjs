#!/usr/bin/env node
// Drift checker for `UpstreamReference` implementations in `opraying/alchemy`
// against live `alchemy/*` runtime Context.Reference keys.
import { readdirSync, readFileSync } from "node:fs"
import { join, relative, sep } from "node:path"

const SKIP_DIRS = new Set(["node_modules", "_build", ".git", "_release", ".mooncakes", "tests", "examples", "internal", "scripts"])
const argv = process.argv.slice(2)
const reportOnly = argv.includes("--report")
const repoRoot = process.cwd()

const toPosix = (p) => p.split(sep).join("/")

function collectFiles(dir, acc = []) {
  for (const ent of readdirSync(dir, { withFileTypes: true })) {
    if (SKIP_DIRS.has(ent.name)) continue
    const full = join(dir, ent.name)
    if (ent.isDirectory()) collectFiles(full, acc)
    else if (ent.name.endsWith(".mbt") && !ent.name.endsWith("_test.mbt")) acc.push(full)
  }
  return acc
}

const files = collectFiles(repoRoot).sort()
const modCache = new Map()
let totalRefs = 0
const unresolved = []

for (const file of files) {
  const src = readFileSync(file, "utf8")
  if (!src.includes("UpstreamReference for")) continue
  const rel = toPosix(relative(repoRoot, file))
  const re = /pub impl (?:@Effect\.)?UpstreamReference for (\w+) with fn reference_id\(\) \{\s*"([^"]+)"/g
  let m
  while ((m = re.exec(src))) {
    totalRefs++
    const [, ty, id] = m
    const before = src.slice(0, m.index)
    const um = [...before.matchAll(/\*\*Upstream\*\*: `([^`]+)`/g)].pop()
    const modSpec = um ? um[1].replace(/\.[^./]+$/, "") : undefined
    let key = null
    if (modSpec) {
      try {
        let mod = modCache.get(modSpec)
        if (!mod) {
          mod = await import(modSpec)
          modCache.set(modSpec, mod)
        }
        for (const v of Object.values(mod)) {
          if (v && (typeof v === "function" || typeof v === "object") && v.key === id) {
            key = v
            break
          }
        }
      } catch (e) {
        unresolved.push({ file: rel, type: ty, id, modSpec, error: String(e?.message ?? e) })
        continue
      }
    }
    if (!key || typeof key.defaultValue !== "function") {
      unresolved.push({ file: rel, type: ty, id, modSpec, error: "Context.Reference key or defaultValue() missing" })
    }
  }
}

console.log(`check-ref-defaults: checked ${totalRefs} reference(s), unresolved=${unresolved.length}`)
if (unresolved.length > 0) {
  for (const u of unresolved) console.error("  - " + JSON.stringify(u))
  if (!reportOnly) process.exit(1)
}
