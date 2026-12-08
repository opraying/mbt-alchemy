#!/usr/bin/env node
// Write or prune MoonBit capability trait bounds (`Has*`) from `moon check` diagnostics.
// Supports both local `opraying/alchemy/*` and `.mooncakes/opraying/effect/*` traits.
//
// Usage: infer-env.mjs [--prune] [--structs] [--dry-run] [path ...]
import { spawnSync } from "node:child_process"
import { existsSync, readdirSync, readFileSync, writeFileSync } from "node:fs"
import { dirname, join } from "node:path"

const argv = process.argv.slice(2)
const flags = new Set(argv.filter((a) => a.startsWith("--")))
const paths = argv.filter((a) => !a.startsWith("--"))
const prune = flags.has("--prune")
const extendStructs = flags.has("--structs")
const dryRun = flags.has("--dry-run")
if (process.env.HOME) process.env.PATH = `${process.env.HOME}/.moon/bin:/opt/homebrew/bin:${process.env.PATH ?? ""}`

function diagnostics() {
  const r = spawnSync("moon", ["check", ...paths, "--target", "js", "--output-json"], {
    encoding: "utf8",
    maxBuffer: 256 * 1024 * 1024,
  })
  const out = []
  for (const line of (r.stdout ?? "").split("\n")) {
    if (!line.startsWith("{")) continue
    try {
      const d = JSON.parse(line)
      if (d.$message_type === "diagnostic") out.push(d)
    } catch {}
  }
  return out
}

const pos = (loc) => {
  const [a, b] = loc.split("-")
  const [l1, c1] = a.split(":").map(Number)
  const [l2, c2] = b.split(":").map(Number)
  return { l1, c1, l2, c2 }
}

const written = (trait) => trait.replace(/^@(?:[\w.-]+\/)*([\w]+)\.(\w+)$/, "@$1.$2")
const FN = /^((?:pub(?:\([a-z]+\))? )?(?:async )?fn)(\[([^\]]*)\])?/

function signatureOf(lines, line) {
  for (let i = line - 1; i >= 0; i--) {
    if (!/^[A-Za-z#]/.test(lines[i])) continue
    if (lines[i].startsWith("#")) continue
    const text = lines.slice(i).join("\n")
    const m = FN.exec(text)
    if (!m) return undefined
    return { start: lines.slice(0, i).join("\n").length + (i > 0 ? 1 : 0), head: m[1], list: m[3], whole: m[0] }
  }
  return undefined
}

function addBound(src, line, typeVar, trait) {
  const sig = signatureOf(src.split("\n"), line)
  if (!sig || sig.list === undefined) return undefined
  const multiline = sig.list.includes("\n")
  const params = sig.list.split(",").map((p) => p.trim()).filter(Boolean)
  const at = params.findIndex((p) => p === typeVar || p.startsWith(typeVar + " :") || p.startsWith(typeVar + ":"))
  if (at < 0) return undefined
  const [name, bounds = ""] = params[at].split(":").map((s) => s.trim())
  const set = bounds ? bounds.split("+").map((s) => s.trim()) : []
  if (set.includes(trait)) return undefined
  set.push(trait)
  params[at] = `${name} : ${set.join(" + ")}`
  const list = multiline ? `\n  ${params.join(",\n  ")},\n` : params.join(", ")
  return src.slice(0, sig.start) + `${sig.head}[${list}]` + src.slice(sig.start + sig.whole.length)
}

function removeBound(src, loc) {
  const { l1, c1, c2 } = pos(loc)
  const lines = src.split("\n")
  const line = lines[l1 - 1]
  const before = line.slice(0, c1 - 1)
  const after = line.slice(c2 - 1)
  let next
  if (/\+\s*$/.test(before)) next = before.replace(/\s*\+\s*$/, "") + after
  else if (/^\s*\+/.test(after)) next = before + after.replace(/^\s*\+\s*/, "")
  else next = before.replace(/\s*:\s*$/, "") + after
  lines[l1 - 1] = next
  return lines.join("\n")
}

function capability(trait, nearFile) {
  const short = written(trait)
  if (short === "@Effect.HasScope") return { method: "scope_cap", proof: "@Effect.Provided[@Effect.Scope]" }
  if (short.startsWith("@")) {
    const [, pkg, traitName] = /^@(\w+)\.(\w+)$/.exec(short) ?? []
    if (!pkg) return undefined
    for (const base of [pkg, join(".mooncakes/opraying/effect", pkg)]) {
      if (!existsSync(base)) continue
      for (const f of readdirSync(base).filter((n) => n.endsWith(".mbt"))) {
        const m = new RegExp(`trait ${traitName} \\{\\s*(?:fn )?(\\w+)\\(Self\\) -> @Effect\\.Provided\\[(\\w+)\\]\\s*\\}`).exec(readFileSync(join(base, f), "utf8"))
        if (m) return { method: m[1], proof: `@Effect.Provided[@${pkg}.${m[2]}]` }
      }
    }
    return undefined
  }
  const dir = dirname(nearFile)
  for (const f of readdirSync(dir).filter((n) => n.endsWith(".mbt"))) {
    const m = new RegExp(`trait ${trait} \\{\\s*(?:fn )?(\\w+)\\(Self\\) -> (@?[\\w.]*Provided\\[.*\\])\\s*\\}`).exec(readFileSync(join(dir, f), "utf8"))
    if (m) return { method: m[1], proof: m[2] }
  }
  return undefined
}

function extendStruct(src, struct, trait, cap) {
  const m = new RegExp(`((?:pub(?:\\(all\\))? |priv )?struct ${struct} \\{\\n)([\\s\\S]*?)(\\n\\})`).exec(src)
  if (!m) return undefined
  const fields = m[2].split("\n").map((l) => l.trim()).filter((l) => l && !l.startsWith("//"))
  if (fields.length === 0 || !fields.every((l) => /Provided\[/.test(l))) return undefined
  const field = cap.method.replace(/_cap$/, "")
  if (fields.some((l) => l.startsWith(field + " :"))) return undefined
  const end = m.index + m[0].length
  const impl = `\n\n///|\nimpl ${written(trait)} for ${struct} with fn ${cap.method}(self) {\n  self.${field}\n}`
  return src.slice(0, m.index) + m[1] + m[2] + `\n  ${field} : ${cap.proof}` + m[3] + impl + src.slice(end)
}

let changed = 0
const unfixable = new Set()
for (let round = 1; round <= 100; round++) {
  const ds = diagnostics()
  const missing = ds
    .filter((d) => d.error_code === 4018)
    .map((d) => ({
      d,
      bound: /^Type (\w+) does not implement trait (\S+): \S+ is missing from its declaration/.exec(d.message),
      impl: /^Type (\w+) does not implement trait (\S+): no `impl` is defined/.exec(d.message),
    }))
    .filter((x) => x.bound || (extendStructs && x.impl))
    .filter((x) => !unfixable.has(`${x.d.path}:${x.d.loc}`))
  const unused = prune ? ds.filter((d) => d.error_code === 53) : []
  if (missing.length === 0 && unused.length === 0) break

  const files = new Map()
  const read = (p) => files.get(p) ?? (files.set(p, readFileSync(p, "utf8")), files.get(p))
  let edits = 0
  const touched = new Set()
  for (const { d, bound, impl } of missing) {
    if (touched.has(d.path)) continue
    let next
    let what
    if (bound) {
      next = addBound(read(d.path), pos(d.loc).l1, bound[1], written(bound[2]))
      what = `+ ${written(bound[2])}`
    } else {
      const cap = capability(impl[2], d.path)
      next = cap && extendStruct(read(d.path), impl[1], impl[2], cap)
      what = `+ ${impl[1]}.${cap?.method.replace(/_cap$/, "")}`
    }
    if (next === undefined) {
      unfixable.add(`${d.path}:${d.loc}`)
      continue
    }
    files.set(d.path, next)
    touched.add(d.path)
    edits++
    console.log(`${what}  ${d.path}:${d.loc.split("-")[0]}`)
  }
  for (const d of unused) {
    if (touched.has(d.path)) continue
    files.set(d.path, removeBound(read(d.path), d.loc))
    touched.add(d.path)
    edits++
    console.log(`- unused bound  ${d.path}:${d.loc.split("-")[0]}`)
  }
  if (edits === 0) break
  changed += edits
  if (dryRun) {
    console.log("infer-env: --dry-run stopping after first round")
    process.exit(0)
  }
  for (const p of touched) writeFileSync(p, files.get(p))
  if ([...touched].length > 0) {
    // `moonfmt -w a b c` only rewrites the last file: one file per moonfmt call.
    spawnSync("xargs", ["-0", "-n", "1", "moonfmt", "-w"], { input: [...touched].join("\0"), encoding: "utf8" })
    for (const p of touched) files.set(p, readFileSync(p, "utf8"))
  }
}
console.log(changed === 0 ? "infer-env: nothing to change" : `infer-env: ${changed} edit(s)`)
