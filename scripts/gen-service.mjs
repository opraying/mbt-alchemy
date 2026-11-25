#!/usr/bin/env node
// Derive Effect service tags, capability traits, accessors, layer builders,
// closure forwarding helpers, and environment capability impls (.mbt -> services.generated.mbt).
// Usage: gen-service.mjs <package-dir> [--check]
import { spawnSync } from "node:child_process"
import { existsSync, mkdtempSync, readdirSync, readFileSync, rmSync, writeFileSync } from "node:fs"
import { tmpdir } from "node:os"
import { dirname, join, resolve } from "node:path"

const args = process.argv.slice(2)
const check = args.includes("--check")
const pkgDir = args.find((a) => !a.startsWith("--"))
if (!pkgDir) {
  console.error("usage: gen-service.mjs <package-dir> [--check]")
  process.exit(2)
}
const fail = (message) => {
  console.error("gen-service: " + message)
  process.exit(1)
}
const outFile = join(pkgDir, "services.generated.mbt")
const pkgPath = join(pkgDir, "moon.pkg")
if (!existsSync(pkgPath)) fail("missing " + pkgPath)
const pkgText = readFileSync(pkgPath, "utf8")
if (!/"[^"]*\/Effect"/.test(pkgText)) {
  fail(pkgDir + "/moon.pkg must import the Effect package (\"opraying/effect/Effect\")")
}

const snake = (s) =>
  s
    .replace(/([A-Z]+)([A-Z][a-z])/g, "$1_$2")
    .replace(/([a-z0-9])([A-Z])/g, "$1_$2")
    .toLowerCase()

const RESERVED_IDENT = new Set([
  "type", "match", "loop", "fn", "let", "mut", "if", "else", "for", "while",
  "in", "is", "as", "pub", "priv", "enum", "struct", "trait", "impl", "with",
  "raise", "try", "catch", "async", "test", "const", "return", "break",
  "continue", "guard", "defer", "self", "local", "resume", "declare",
  "extern", "module", "method", "open", "sealed", "abstract", "derive",
  "noraise", "using", "include", "namespace", "ref", "use", "where", "import",
  "export", "default", "class", "interface", "void", "null", "undefined",
  "typeof", "instanceof", "new", "delete", "yield", "await", "static",
  "super", "this", "true", "false", "do", "switch", "case", "finally",
  "throw", "var", "function", "package", "implements", "protected", "public",
  "private", "alias", "typealias", "traitalias", "fnalias", "suberror",
  "view", "bench", "main", "init", "isnot", "not", "and", "or", "xor",
  "lsl", "lsr", "asr", "land", "lor", "lxor", "shl", "shr", "final",
  "unsafe", "mod", "throws", "extends", "virtual", "override", "synchronized",
  "volatile", "transient", "debugger", "native", "become", "box", "macro",
  "dyn", "move", "operator", "constructor", "assert",
  "ignore", "lazy", "opaque", "rec", "inline", "readonly",
])
const safeIdent = (s) => (RESERVED_IDENT.has(s) ? s + "_" : s)
const escapeRe = (s) => s.replace(/[.*+?^${}()|[\]\\]/g, "\\$&")

function splitTop(src) {
  const out = []
  let depth = 0
  let cur = ""
  for (const ch of src) {
    if ("([{".includes(ch)) depth++
    else if (")]}".includes(ch)) depth--
    if (ch === "," && depth === 0) {
      if (cur.trim()) out.push(cur.trim())
      cur = ""
    } else cur += ch
  }
  if (cur.trim()) out.push(cur.trim())
  return out
}

function findTopArrow(src) {
  let depth = 0
  for (let i = 0; i < src.length - 1; i++) {
    const ch = src[i]
    if ("([{".includes(ch)) depth++
    else if (")]}".includes(ch)) depth--
    else if (depth === 0 && ch === "-" && src[i + 1] === ">") return i
  }
  return -1
}

function findModRoot(startDir) {
  let cur = resolve(startDir)
  for (let i = 0; i < 16; i++) {
    if (existsSync(join(cur, "moon.mod")) || existsSync(join(cur, "moon.mod.json"))) return cur
    const parent = dirname(cur)
    if (parent === cur) break
    cur = parent
  }
  return resolve(startDir)
}

const modRoot = findModRoot(pkgDir)
let modName = ""
try {
  const modFile = existsSync(join(modRoot, "moon.mod")) ? join(modRoot, "moon.mod") : join(modRoot, "moon.mod.json")
  const modJson = JSON.parse(readFileSync(modFile, "utf8"))
  if (typeof modJson?.name === "string") modName = modJson.name
} catch {}

function parsePkgImports(src) {
  const map = new Map()
  const blockRe = /import\s*\{([\s\S]*?)\}(?:\s*for\s*"([^"]+)")?/g
  let bm
  while ((bm = blockRe.exec(src))) {
    if (bm[2] && bm[2] !== "main") continue
    const entryRe = /"([^"]+)"(?:\s+(?:as\s+@?|@)([A-Za-z0-9_]+))?/g
    let em
    while ((em = entryRe.exec(bm[1]))) {
      const fullPath = em[1]
      const alias = em[2] ?? fullPath.split("/").pop()
      map.set(alias, fullPath)
    }
  }
  return map
}
const pkgImports = parsePkgImports(pkgText)

function resolvePackageDir(pkgAlias) {
  const fullPath = pkgImports.get(pkgAlias)
  if (fullPath) {
    if (modName && fullPath.startsWith(modName + "/")) {
      const localDir = join(modRoot, fullPath.slice(modName.length + 1))
      if (existsSync(localDir)) return localDir
    }
    const cakeDir = join(modRoot, ".mooncakes", fullPath)
    if (existsSync(cakeDir)) return cakeDir
  }
  const direct = join(modRoot, pkgAlias)
  if (existsSync(direct)) return direct
  const effCake = join(modRoot, ".mooncakes/opraying/effect", pkgAlias)
  if (existsSync(effCake)) return effCake
  return undefined
}

const capCache = new Map()
function findCapabilityInDir(dir, svcName, excludeFile = "") {
  const cacheKey = dir + "::" + svcName + "::" + excludeFile
  if (capCache.has(cacheKey)) return capCache.get(cacheKey)
  if (!dir || !existsSync(dir)) return undefined
  const mbtFiles = readdirSync(dir)
    .filter((f) => f.endsWith(".mbt") && !f.endsWith("_test.mbt") && f !== excludeFile)
    .sort()
  const re = new RegExp(
    "(pub(?:\\(open\\))?\\s+)?trait\\s+(Has[A-Za-z0-9_]+)\\s*\\{\\s*(?:fn\\s+)?([a-z0-9_]+)\\s*\\(\\s*Self\\s*\\)\\s*->\\s*(?:@Effect\\.)?Provided\\[\\s*" +
      escapeRe(svcName) +
      "\\s*,?\\s*\\]\\s*\\}",
  )
  for (const f of mbtFiles) {
    const m = re.exec(readFileSync(join(dir, f), "utf8"))
    if (m) {
      const found = { trait: m[2], method: m[3], isPubTrait: Boolean(m[1]) }
      capCache.set(cacheKey, found)
      return found
    }
  }
  capCache.set(cacheKey, undefined)
  return undefined
}

const files = readdirSync(pkgDir)
  .filter((f) => f.endsWith(".mbt") && !f.endsWith("_test.mbt") && !f.endsWith(".generated.mbt"))
  .sort()

function parseDirective(lines) {
  for (const raw of lines) {
    const line = raw.trim()
    const svc = /^\/\/\/ @service(?:\s+id="([^"]*)")?\s*$/.exec(line)
    if (svc) return { kind: "service", serviceId: svc[1] }
    if (line === "/// @env") return { kind: "env" }
  }
  return undefined
}

const serviceDecls = []
const envDecls = []

for (const file of files) {
  const text = readFileSync(join(pkgDir, file), "utf8")
  for (const block of text.split(/^\/\/\/\|$/m)) {
    const lines = block.split("\n")
    const at = lines.findIndex((l) => /^(?:pub(?:\(all\))? |priv )?(?:struct|enum|type) \w+/.test(l))
    if (at < 0) continue
    const dir = parseDirective(lines.slice(0, at))
    if (!dir) continue
    const head = /^(pub(?:\(all\))? |priv )?struct (\w+)(\[[^\]]*\])? \{$/.exec(lines[at])
    if (!head) fail(file + ": @service/@env applies to structs, got \"" + lines[at] + "\"")
    if (head[3]) fail(file + ": " + head[2] + " cannot be generic")
    const end = lines.findIndex((l, i) => i > at && l === "}")
    if (end < 0) fail(file + ": unterminated struct " + head[2])
    const body = lines.slice(at + 1, end)
    const isPub = (head[1] ?? "").startsWith("pub")
    const structName = head[2]

    if (dir.kind === "service") {
      if (dir.serviceId === undefined || dir.serviceId === "") {
        fail(file + ": " + structName + " requires id=\"...\"")
      }
      const fields = []
      for (const raw of body) {
        const line = raw.trim()
        if (!line || line.startsWith("//")) continue
        const fm = /^(priv )?(?:mut )?(\w+) : (.+?),?$/.exec(line)
        if (!fm) fail(file + ": cannot parse field \"" + line + "\" in " + structName)
        fields.push({ isPriv: Boolean(fm[1]), name: fm[2], type: fm[3] })
      }
      serviceDecls.push({ name: structName, serviceId: dir.serviceId, isPub, file, fields })
    } else {
      const envFields = []
      for (const raw of body) {
        const line = raw.trim()
        if (!line || line.startsWith("//")) continue
        const fm = /^(?:priv )?(?:mut )?(\w+) : (.+?),?$/.exec(line)
        if (!fm) fail(file + ": cannot parse field \"" + line + "\" in " + structName)
        const pm = /^(?:@Effect\.)?Provided\[(.+)\]$/.exec(fm[2].trim())
        if (!pm) fail(file + ": @env field " + structName + "." + fm[1] + " must be @Effect.Provided[S], got " + fm[2])
        envFields.push({ fieldName: fm[1], svcType: pm[1].trim() })
      }
      if (envFields.length === 0) fail(file + ": @env struct " + structName + " needs at least one field")
      envDecls.push({ name: structName, isPub, file, envFields })
    }
  }
}

if (serviceDecls.length === 0 && envDecls.length === 0) {
  fail("no \"/// @service\" or \"/// @env\" struct found in " + pkgDir)
}

const localServiceNames = new Set(serviceDecls.map((d) => d.name))
function resolveEnvCapability(svcType, envDecl) {
  if (svcType === "@Effect.Scope") {
    return { traitName: "@Effect.HasScope", methodName: "scope_cap", isPubTrait: true }
  }
  const qm = /^@([A-Za-z0-9_]+)\.([A-Za-z0-9_]+)$/.exec(svcType)
  if (qm) {
    const [, pkgAlias, svcName] = qm
    const extDir = resolvePackageDir(pkgAlias)
    const found = findCapabilityInDir(extDir, svcName)
    if (!found) fail(envDecl.file + ": cannot locate trait Has* in @" + pkgAlias + " for " + svcType)
    return { traitName: "@" + pkgAlias + "." + found.trait, methodName: found.method, isPubTrait: found.isPubTrait }
  }
  if (localServiceNames.has(svcType)) {
    return { traitName: "Has" + svcType, methodName: snake(svcType) + "_cap", isPubTrait: true }
  }
  const found = findCapabilityInDir(pkgDir, svcType, "services.generated.mbt")
  if (!found) fail(envDecl.file + ": cannot locate local trait Has* for " + svcType)
  return { traitName: found.trait, methodName: found.method, isPubTrait: found.isPubTrait }
}

function classifyServiceField(rawType) {
  const t = rawType.trim()
  if (!t.startsWith("(")) return { kind: "data" }
  const arrowIdx = findTopArrow(t)
  if (arrowIdx < 0) return { kind: "data" }
  const paramsRaw = t.slice(0, arrowIdx).trim()
  if (!paramsRaw.startsWith("(") || !paramsRaw.endsWith(")")) return { kind: "data" }
  const retStr = t.slice(arrowIdx + 2).trim()
  const effMatch = /^(?:@Effect\.)?Effect\[(.+)\]$/.exec(retStr)
  if (!effMatch) return { kind: "data" }
  const effArgs = splitTop(effMatch[1])
  if (effArgs.length !== 3) return { kind: "skip", reason: "Effect expects 3 type arguments" }
  if (effArgs[2] !== "@Effect.NoEnv" && effArgs[2] !== "NoEnv") {
    return { kind: "skip", reason: "field requires non-empty R (" + effArgs[2] + ")" }
  }
  const params = splitTop(paramsRaw.slice(1, -1))
  return { kind: "forward", params, retA: effArgs[0], retE: effArgs[1] }
}

const blocks = []
for (const d of serviceDecls) {
  const vis = d.isPub ? "pub " : ""
  const traitVis = d.isPub ? "pub(open) " : ""
  const unusedAttr = d.isPub ? "" : "#warnings(\"-unused_value\")\n"
  const traitName = "Has" + d.name
  const accessor = safeIdent(snake(d.name))
  const cap = accessor + "_cap"
  const upDoc = "/// - **Upstream**: `" + d.serviceId + "` (`Context.Service` tag)"
  const extDoc = "/// - **Extension**: Derived capability helper for `" + d.serviceId + "` in `opraying/alchemy`."

  blocks.push(
    "/// Service tag implementation identifying `" + d.name + "` under `" + d.serviceId + "`.\n///\n" +
      upDoc + "\n" +
      vis + "impl @Effect.ServiceTag for " + d.name + " with fn service_id() {\n  \"" + d.serviceId + "\"\n}",
  )
  if (d.isPub) blocks.push("pub extend " + d.name + " with @Effect.ServiceTag::{service_id}")
  blocks.push(
    "/// Capability proof that `" + d.name + "` is present in the environment.\n///\n" +
      extDoc + "\n" +
      traitVis + "trait " + traitName + " {\n  fn " + cap + "(Self) -> @Effect.Provided[" + d.name + "]\n}",
  )
  blocks.push(unusedAttr + vis + "impl " + traitName + " for @Effect.Provided[" + d.name + "] with fn " + cap + "(self) {\n  self\n}")
  blocks.push(
    "/// Read `" + d.name + "` from the Effect environment.\n///\n" +
      extDoc + "\n" +
      unusedAttr + vis + "fn[E, R : " + traitName + "] " + accessor + "() -> @Effect.Effect[" + d.name + ", E, R] {\n  @Effect.service(" + traitName + "::" + cap + ")\n}",
  )
  blocks.push(
    "/// Build a `Layer` providing a constant `" + d.name + "` value.\n///\n" +
      extDoc + "\n" +
      unusedAttr + vis + "fn[E, RIn] " + d.name + "::layer_succeed(value : " + d.name + ") -> @Effect.Layer[@Effect.Provided[" + d.name + "], E, RIn] {\n  @Effect.Layer::succeed(value)\n}",
  )
  blocks.push(
    "/// Build a `Layer` constructing `" + d.name + "` from an effect.\n///\n" +
      extDoc + "\n" +
      unusedAttr + vis + "fn[E, RIn] " + d.name + "::layer(make : @Effect.Effect[" + d.name + ", E, RIn]) -> @Effect.Layer[@Effect.Provided[" + d.name + "], E, RIn] {\n  @Effect.Layer::effect(make)\n}",
  )

  for (const f of d.fields) {
    if (d.isPub && f.isPriv) continue
    const classified = classifyServiceField(f.type)
    if (classified.kind !== "forward") continue
    const paramDecls = classified.params.map((pt, i) => "arg" + i + " : " + pt).join(", ")
    const callArgs = classified.params.map((_, i) => "arg" + i).join(", ")
    blocks.push(
      "/// Forward `" + f.name + "` through `" + d.name + "`.\n///\n" +
        extDoc + "\n" +
        unusedAttr + vis + "fn[R : " + traitName + "] " + d.name + "::" + f.name + "_(" + paramDecls + ") -> @Effect.Effect[" + classified.retA + ", " + classified.retE + ", R] {\n  " + accessor + "().flat_map(fn(s) { (s." + f.name + ")(" + callArgs + ").relax() })\n}",
    )
  }
}

for (const d of envDecls) {
  for (const f of d.envFields) {
    const capInfo = resolveEnvCapability(f.svcType, d)
    const emitPub = d.isPub && capInfo.isPubTrait
    const vis = emitPub ? "pub " : ""
    blocks.push(vis + "impl " + capInfo.traitName + " for " + d.name + " with fn " + capInfo.methodName + "(self) {\n  self." + f.fieldName + "\n}")
    if (emitPub) blocks.push("pub extend " + d.name + " with " + capInfo.traitName + "::{" + capInfo.methodName + "}")
  }
}

function formatted(text) {
  const dir = mkdtempSync(join(tmpdir(), "gen-service-"))
  try {
    const file = join(dir, "out.mbt")
    writeFileSync(file, text)
    const r = spawnSync("moonfmt", ["-w", file], { encoding: "utf8" })
    if (r.status !== 0) fail("moonfmt failed:\n" + r.stdout + r.stderr)
    return readFileSync(file, "utf8")
  } finally {
    rmSync(dir, { recursive: true, force: true })
  }
}

const text = formatted(
  "// Generated by scripts/gen-service.mjs from the \"/// @service\" and \"/// @env\" structs of this package. Do not edit.\n\n" +
    blocks.map((b) => "///|\n" + b + "\n").join("\n"),
)
if (check) {
  const current = existsSync(outFile) ? readFileSync(outFile, "utf8") : ""
  if (current !== text) fail(outFile + " is out of date (run without --check)")
  console.log("gen-service: " + outFile + " is up to date")
} else {
  const current = existsSync(outFile) ? readFileSync(outFile, "utf8") : undefined
  if (current !== text) {
    writeFileSync(outFile, text)
    console.log("gen-service: " + outFile + " written")
  } else {
    console.log("gen-service: " + outFile + " unchanged")
  }
}
