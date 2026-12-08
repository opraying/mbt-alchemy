#!/usr/bin/env node
// Semantic MoonBit binding generator for Alchemy v2 and all 37 `@alchemy.run/*` packages.
// Reads sharded IR from `_build/tsrs-ir.json` (or computes via `loadAlchemyIR`) and emits
// write-if-changed `.generated.mbt` + `moon.pkg` files across all 56 sharded packages.
//
// Usage:
//   node scripts/gen-alchemy.mjs [--pkg Name]... [--check] [--dry-run]
import { spawnSync } from "node:child_process"
import { existsSync, lstatSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, readlinkSync, rmSync, symlinkSync, unlinkSync, writeFileSync } from "node:fs"
import { tmpdir } from "node:os"
import { dirname, join, relative } from "node:path"
import { ALL_MBT_PACKAGES, GENERATED_PACKAGE_SPECS } from "./alchemy-manifest.mjs"
import { loadAlchemyIR } from "./tsrs-ir.mjs"
import { buildEnvModel } from "./gen-env.mjs"

const argv = process.argv.slice(2)
const checkMode = argv.includes("--check")
const dryRun = argv.includes("--dry-run")
const noFormat = argv.includes("--no-fmt")
const requestedPkgs = []
for (let i = 0; i < argv.length; i++) {
  if (argv[i] === "--pkg" && argv[i + 1]) requestedPkgs.push(argv[++i])
}

const EXTERNAL_GENERATED_FILES = new Set([
  "resources.generated.mbt",
  "schemas.generated.mbt",
  "services.generated.mbt",
])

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
  "dyn", "move", "operator", "constructor", "assert", "ignore", "lazy",
  "opaque", "rec", "inline", "readonly", "string", "bool", "int", "double", "member",
])

const RESERVED_TYPES = new Set([
  "Option", "Result", "Array", "FixedArray", "ReadonlyArray", "Map", "Set",
  "String", "Bytes", "Bool", "Boolean", "Byte", "Char", "Int", "Int16",
  "Int32", "Int64", "UInt", "UInt16", "UInt64", "Float", "Double", "BigInt",
  "Unit", "Error", "Failure", "Self", "Any", "Never", "Unknown", "Object",
  "Function", "Symbol", "Json", "Ref", "Iter", "Iter2", "StringView",
  "BytesView", "ArrayView", "E", "R", "A", "T",
  ...ALL_MBT_PACKAGES,
])

function snake(s) {
  return String(s ?? "")
    .replace(/([A-Z]+)([A-Z][a-z])/g, "$1_$2")
    .replace(/([a-z0-9])([A-Z])/g, "$1_$2")
    .replace(/[^A-Za-z0-9_]/g, "_")
    .replace(/_+/g, "_")
    .replace(/^_|_$/g, "")
    .toLowerCase()
}

function pascal(s) {
  const parts = String(s ?? "")
    .replace(/[^A-Za-z0-9_]/g, " ")
    .split(/[\s_]+/)
    .filter(Boolean)
  if (parts.length === 0) return "ResourceHandle"
  const out = parts.map((w) => w[0].toUpperCase() + w.slice(1)).join("")
  return /^[A-Z]/.test(out) ? out : "R" + out
}

function safeIdent(s) {
  let out = snake(s)
  if (!out) out = "arg"
  if (/^\d/.test(out)) out = "p_" + out
  if (RESERVED_IDENT.has(out)) out = out + "_"
  return out
}

function cleanDoc(raw) {
  if (!raw) return ""
  const s = String(raw)
    .replace(/[\r\n\t]+/g, " ")
    .replace(/\s+/g, " ")
    .trim()
  if (s.length <= 240) return s
  // Prefer ending on a sentence boundary over a hard cut mid-word.
  const cut = s.slice(0, 240)
  const end = Math.max(cut.lastIndexOf(". "), cut.lastIndexOf("; "))
  return end >= 80 ? cut.slice(0, end + 1) : cut.replace(/\s+\S*$/, "") + " …"
}

function allocUnique(usedSet, preferred, fallbackSuffix = "_2") {
  let cand = preferred
  if (!usedSet.has(cand)) {
    usedSet.add(cand)
    return cand
  }
  let idx = 2
  while (usedSet.has(`${preferred}_${idx}`)) idx++
  cand = idx === 2 && fallbackSuffix !== "_2" && !usedSet.has(`${preferred}${fallbackSuffix}`)
    ? `${preferred}${fallbackSuffix}`
    : `${preferred}_${idx}`
  usedSet.add(cand)
  return cand
}

function scanHandWrittenOverlay(pkgDir) {
  const types = new Set(RESERVED_TYPES)
  const fns = new Set()
  if (!existsSync(pkgDir)) return { types, fns }
  for (const f of readdirSync(pkgDir)) {
    if (!f.endsWith(".mbt") || f.endsWith("_test.mbt") || (f.endsWith(".generated.mbt") && !EXTERNAL_GENERATED_FILES.has(f))) {
      continue
    }
    const src = readFileSync(join(pkgDir, f), "utf8")
    for (const m of src.matchAll(/^pub(?:\(all\))?\s+(?:type|struct|enum|suberror|typealias)\s+(\w+)/gm)) {
      types.add(m[1])
    }
    for (const m of src.matchAll(/^pub(?:\s+async)?\s+fn(?:\[[^\]]+\])?\s+(?:\w+::)?(\w+)\s*\(/gm)) {
      if (!m[0].includes("::")) fns.add(m[1])
    }
  }
  return { types, fns }
}

function prefixDeclName(spec, modSubpath, declName, forType = false) {
  if (!spec.prefix || modSubpath === ".") {
    return forType ? pascal(declName) : safeIdent(declName)
  }
  const subParts = modSubpath.split("/").filter(Boolean)
  const subPrefix = subParts.map((p) => pascal(p)).join("")
  const cleanDecl = declName
  if (forType) {
    const pDecl = pascal(cleanDecl)
    if (pDecl.toLowerCase().startsWith(subPrefix.toLowerCase())) return pDecl
    return subPrefix + pDecl
  } else {
    const sDecl = safeIdent(cleanDecl)
    const sSub = snake(subParts.join("_"))
    if (!sSub) return sDecl
    if (sDecl.startsWith(sSub + "_") || sDecl === sSub) return sDecl
    return safeIdent(`${sSub}_${cleanDecl}`)
  }
}

function exprFromMbtToJs(varName, mbtKind) {
  switch (mbtKind) {
    case "String":
    case "Bool":
    case "Double":
      return `@ffi.js(${varName})`
    case "Array[String]":
      return `@ffi.ffi_str_array_to_js(${varName})`
    case "Map[String, String]":
      return `@ffi.ffi_str_map_to_js(${varName})`
    default:
      return `@ffi.ffi_json_to_js(${varName})`
  }
}

function literalsDoc(field) {
  const lits = field?.literals
  if (!Array.isArray(lits) || lits.length === 0 || lits.length > 24) return ""
  return ` One of ${lits.map((l) => "`" + JSON.stringify(l) + "`").join(", ")}.`
}

// Emit a `/// - \`name\`: doc` line per parameter that carries a doc or a literal domain.
function pushParamDocs(lines, paramSpecs) {
  const rows = []
  for (const p of paramSpecs) {
    const text = ((p.doc ?? "") + literalsDoc(p)).trim()
    if (text) rows.push(`/// - \`${p.pName}\`: ${text}`)
  }
  if (rows.length === 0) return
  lines.push(...rows)
  lines.push(`///`)
}

// Public parameter type for an IR kind: sequence inputs are borrowed views (`Array` coerces
// implicitly at call sites), per the idiom guide's "prefer ArrayView[T] inputs" rule.
function mbtParamType(mbtKind) {
  return mbtKind === "Array[String]" ? "ArrayView[String]" : mbtKind
}

// Resource props are upstream `Input<T>` (a value or an `Output<T>`): each kind takes the
// matching `@Alchemy.*Input` trait object, so literals and Outputs both coerce implicitly.
const INPUT_TRAITS = {
  String: ["StringInput", "string_input"],
  Bool: ["BoolInput", "bool_input"],
  Double: ["NumberInput", "number_input"],
  "Array[String]": ["StringListInput", "string_list_input"],
  "Map[String, String]": ["StringMapInput", "string_map_input"],
  Json: ["JsonInput", "json_input"],
}

function inputTrait(mbtKind) {
  return INPUT_TRAITS[mbtKind] ?? INPUT_TRAITS.Json
}

function inputParamType(mbtKind) {
  return `&@Alchemy.${inputTrait(mbtKind)[0]}`
}

function inputToJs(varName, mbtKind) {
  return `@ffi.js(${varName}.${inputTrait(mbtKind)[1]}())`
}

// Attribute getter: MoonBit type of the Output and the Resource accessor that decodes the
// upstream value into that representation (see Alchemy/input.mbt).
function attrGetter(attr) {
  const k = attr.mbtKind
  const opt = Boolean(attr.optional)
  if (k === "String") return opt ? ["String?", "attr_opt_string"] : ["String", "attr"]
  if (k === "Bool") return opt ? ["Bool?", "attr_opt_bool"] : ["Bool", "attr"]
  if (k === "Double") return opt ? ["Double?", "attr_opt_double"] : ["Double", "attr"]
  if (k === "Array[String]") return ["Array[String]", "attr_string_list"]
  if (k === "Map[String, String]") return ["Map[String, String]", "attr_string_map"]
  return ["Json", "attr_json"]
}

// Function results: MoonBit type and the `@ffi` decoder from the upstream JS value.
const RESULT_DECODERS = {
  Unit: "@ffi.ffi_to_unit",
  String: "@ffi.ffi_to_string",
  "String?": "@ffi.ffi_to_opt_string",
  Bool: "@ffi.ffi_to_bool",
  "Bool?": "@ffi.ffi_to_opt_bool",
  Double: "@ffi.ffi_to_double",
  "Double?": "@ffi.ffi_to_opt_double",
  "Array[String]": "@ffi.ffi_js_to_str_array",
  "Map[String, String]": "@ffi.ffi_to_str_map",
  Json: "@ffi.ffi_js_to_json",
}

function resultType(d) {
  const k = d.retMbtKind && RESULT_DECODERS[d.retMbtKind] ? d.retMbtKind : "Json"
  return [k, RESULT_DECODERS[k]]
}

function splitTopLevelArgs(s) {
  const out = []
  let depth = 0
  let cur = ""
  for (const ch of s) {
    if ("<([{".includes(ch)) depth++
    else if (">)]}".includes(ch)) depth--
    if (ch === "," && depth === 0) {
      out.push(cur.trim())
      cur = ""
      continue
    }
    cur += ch
  }
  if (cur.trim()) out.push(cur.trim())
  return out
}

function splitTopLevelUnion(s) {
  const out = []
  let depth = 0
  let cur = ""
  for (const ch of s) {
    if ("<([{".includes(ch)) depth++
    else if (">)]}".includes(ch)) depth--
    if (ch === "|" && depth === 0) {
      out.push(cur.trim())
      cur = ""
      continue
    }
    cur += ch
  }
  if (cur.trim()) out.push(cur.trim())
  return out.filter(Boolean)
}

// `Layer<ROut, E, RIn>` / `Effect<A, E, R>` at the end of a TS type -> { error, requires }.
function effectChannels(tsType, head) {
  const m = new RegExp(`${head}<(.*)>\\s*$`).exec(String(tsType ?? "").replace(/\s+/g, " "))
  if (!m) return undefined
  const args = splitTopLevelArgs(m[1])
  if (args.length !== 3) return undefined
  return { error: splitTopLevelUnion(args[1]), requires: splitTopLevelUnion(args[2]).filter((r) => r !== "never") }
}

// Upstream `Layer<_, never, _>` cannot fail: `NoError`. Anything else decodes into `AlchemyError`.
function layerErrorType(tsType) {
  const ch = effectChannels(tsType, "Layer")
  return ch && ch.error.length === 1 && ch.error[0] === "never" ? "@Effect.NoError" : "@Alchemy.AlchemyError"
}

function tsSignatureDoc(tsType) {
  const s = String(tsType ?? "").replace(/\s+/g, " ").trim()
  if (!s) return undefined
  return s.length > 240 ? s.slice(0, 239) + "…" : s
}

// `/// - **Requires**: ...` names the Effect services an upstream layer/effect needs at run time.
// They are not tracked in the MoonBit environment type (provider layers are erased by
// `ConfiguredStack::create`), so the doc is the contract.
function pushChannelDocs(lines, tsType, head, sigType = tsType) {
  const ch = effectChannels(tsType, head)
  if (ch && ch.requires.length > 0) {
    const names = ch.requires.map((r) => "`" + r.replace(/`/g, "") + "`")
    const shown = names.length > 12 ? names.slice(0, 12).join(", ") + `, … (${names.length} total)` : names.join(", ")
    lines.push(`/// - **Requires**: ${shown}`)
  }
  const sig = tsSignatureDoc(sigType)
  if (sig) lines.push(`/// - **TS Signature**: \`${sig.replace(/`/g, "'")}\``)
}

function isErrorClassDecl(d) {
  const n = d.name
  if (/^(Provider|Adapter|Config|Statement|Prepared|Client|Channel)$/.test(n)) return false
  if (/(Error|Failed|Exception|Conflict|Denied|NotFound|AlreadyExists|Timeout)$/.test(n)) return true
  return Boolean(d.tsType && (d.tsType.includes("YieldableError") || d.tsType.includes("TaggedError")))
}

function isNamespaceReexportValue(d) {
  if (d.kind !== "value") return false
  const t = d.tsType ?? ""
  if (/^typeof import\(/.test(t) || /^typeof [A-Z]/.test(t)) return true
  // Bundler namespace artifacts (`index_d_exports`, `d1_exports`) emitted by rolldown/tsdown
  // into `.d.ts` files; they are not real runtime exports (verified by check-runtime-exports.mjs).
  return /_exports$/.test(d.name) && (/(^|_)d_exports$/.test(d.name) || /^typeof [a-z0-9_]+_exports$/.test(t) || t === "")
}

function formatWithMoonfmt(fileMap) {
  if (noFormat) return fileMap
  const keys = Object.keys(fileMap)
  if (keys.length === 0) return fileMap
  const work = mkdtempSync(join(tmpdir(), "mbt-alchemy-fmt-"))
  const out = {}
  try {
    const tmpPaths = []
    for (let i = 0; i < keys.length; i++) {
      const k = keys[i]
      const tmpFile = join(work, `f${i}.mbt`)
      writeFileSync(tmpFile, fileMap[k])
      tmpPaths.push([k, tmpFile])
    }
    // `moonfmt -w a b c` only rewrites the last file: one file per moonfmt call.
    spawnSync("xargs", ["-0", "-P", "8", "-n", "1", "moonfmt", "-w"], {
      input: tmpPaths.map((x) => x[1]).join("\0"),
      encoding: "utf8",
      maxBuffer: 32 * 1024 * 1024,
    })
    for (const [origKey, tmpFile] of tmpPaths) {
      out[origKey] = readFileSync(tmpFile, "utf8")
    }
  } finally {
    rmSync(work, { recursive: true, force: true })
  }
  return out
}

// ---- environments (see scripts/gen-env.mjs) ------------------------------------------------

const isBarrelSub = (sub) => sub === "." || sub === "index"

function sortedModules(shardData) {
  return [...(shardData?.modules ?? [])].sort((a, b) => {
    if (isBarrelSub(a.subpath) && !isBarrelSub(b.subpath)) return 1
    if (!isBarrelSub(a.subpath) && isBarrelSub(b.subpath)) return -1
    return a.subpath.localeCompare(b.subpath)
  })
}

// Same allocation order as the resource branch of generatePackage, so handle names are known
// to every package (capability traits and provider outputs reference them) before emission.
function preallocHandles(spec, shardData, usedTypes) {
  const out = {}
  const seenTypes = new Set()
  const seenRoot = new Set()
  for (const mod of sortedModules(shardData)) {
    for (const d of mod.decls) {
      if (d.kind !== "resource") continue
      const rootKey = `resource:${d.name}`
      if (isBarrelSub(mod.subpath) && seenRoot.has(rootKey)) continue
      seenRoot.add(rootKey)
      if (seenTypes.has(d.resourceType)) continue
      seenTypes.add(d.resourceType)
      out[d.resourceType] = allocUnique(usedTypes, prefixDeclName(spec, mod.subpath, d.name, true), "Handle")
    }
  }
  return out
}

// Per-package emission context: resolves capability references and records imports.
function makeEnvCtx(pkg, model, usedTypes) {
  const imports = new Set()
  const ref = (owner, name) => {
    if (owner === pkg) return name
    imports.add(`opraying/alchemy/${owner}`)
    return `@${owner}.${name}`
  }
  const root = model.familyRoot[model.familyOf[pkg]]
  const importable = (owner) => owner === pkg || owner === root || Object.values(model.familyRoot).includes(owner)
  const coreTrait = (cap) => {
    if (cap.imp) imports.add(cap.imp)
    return cap.trait
  }
  const coreSvc = (cap) => {
    if (cap.imp) imports.add(cap.imp)
    return cap.svc
  }
  // Capability -> trait reference (undefined when it cannot be referenced from `pkg`).
  const traitOf = (cap) => {
    if (!cap) return undefined
    if (cap.kind === "core") return coreTrait(cap)
    if (cap.kind === "providerOnly") return undefined
    if (!importable(cap.pkg)) return undefined
    return ref(cap.pkg, cap.trait)
  }
  // Requirements -> { bounds, untracked }.
  const requirements = (members) => {
    const bounds = []
    const untracked = []
    for (const m of members ?? []) {
      const t = traitOf(model.resolve(m, pkg))
      if (t) {
        if (!bounds.includes(t)) bounds.push(t)
      } else untracked.push(m.text ?? m.name ?? (m.resourceType ? `Provider<${m.resourceType}>` : m.key ?? "?"))
    }
    return { bounds, untracked }
  }
  const genericParam = (name, req) =>
    req.untracked.length === 0 && req.bounds.length > 0 ? `${name} : ${req.bounds.join(" + ")}` : name
  // A resource type can be declared by several families (`Kubernetes.HelmChart` in Aws EKS and in
  // Kubernetes): only the handle of this package or of its family root is referenced.
  const providerOf = (resourceType) => {
    for (const owner of [pkg, root]) {
      const h = model.handlesByPkg[owner]?.[resourceType]
      if (h) return `@Effect.Provided[@Alchemy.ProviderOf[${ref(owner, h)}]]`
    }
    return undefined
  }
  // Layer output -> { type, extra } (extra: lines for a per-layer output type).
  const layerOut = (members, fnName) => {
    const caps = (members ?? []).map((m) => model.resolve(m, pkg)).filter(Boolean)
    const col = caps.find((c) => c.kind === "collection" && importable(c.pkg))
    if (col) return { type: ref(col.pkg, col.type), extra: [] }
    const usable = caps.filter((c) => (c.kind === "providerOnly" || c.kind === "selfProvider" ? providerOf(c.resourceType) : traitOf(c)))
    if (usable.length === 0) return { type: "@Effect.NoEnv", extra: [] }
    if (usable.length === 1) {
      const c = usable[0]
      if (c.kind === "providerOnly" || c.kind === "selfProvider") return { type: providerOf(c.resourceType), extra: [] }
      if (c.kind === "core") return { type: `@Effect.Provided[${coreSvc(c)}]`, extra: [] }
      return { type: `@Effect.Provided[${ref(c.pkg, c.type)}]`, extra: [] }
    }
    const tyName = allocUnique(usedTypes, `${pascal(fnName)}Out`, "Services")
    const extra = [
      `///|`,
      `/// The services \`${fnName}\` outputs (phantom; see its \`- **TS Signature**\`).`,
      `#external`,
      `pub type ${tyName}`,
      "",
    ]
    const seen = new Set()
    for (const c of usable) {
      if (c.kind === "providerOnly") continue
      const t = traitOf(c)
      if (!t || seen.has(t)) continue
      seen.add(t)
      extra.push(`///|`, `pub impl ${t} for ${tyName} with fn ${c.method}(self) {`, `  @Alchemy.capability(self)`, `}`, "")
    }
    return { type: tyName, extra }
  }
  return { imports, ref, traitOf, requirements, genericParam, layerOut, importable }
}

function envDoc(lines, req) {
  if (req.untracked.length > 0) {
    const names = [...new Set(req.untracked)].map((n) => "`" + String(n).replace(/`/g, "'") + "`")
    lines.push(`/// - **Environment**: unchecked; upstream requirements ${names.slice(0, 6).join(", ")}${names.length > 6 ? ", …" : ""} have no MoonBit capability`)
  }
}

// Capability declarations owned by `pkg`: family services and collections (family roots),
// self-provider traits, and impls proving what a provider bundle outputs.
function capabilityFile(pkg, model, ctx, obligations) {
  const out = [`// Generated by scripts/gen-alchemy.mjs (environment model, scripts/gen-env.mjs) — DO NOT EDIT BY HAND.`, ""]
  const block = (doc, typeName, trait, method, upstream) => {
    out.push(`///|`, `/// ${doc} Phantom: no value exists at run time.`, `///`, `/// - **Upstream**: \`${upstream}\``, `#external`, `pub type ${typeName}`, "")
    out.push(`///|`, `/// Capability proof that \`${typeName}\` is present in an environment \`R\`.`, `pub(open) trait ${trait} {`, `  fn ${method}(Self) -> @Effect.Provided[${typeName}]`, `}`, "")
    out.push(`///|`, `pub impl ${trait} for @Effect.Provided[${typeName}] with fn ${method}(self) {`, `  self`, `}`, "")
    forwarders(trait, method)
  }
  const forwarders = (trait, method) => {
    out.push(`///|`, `pub impl[P : ${trait}] ${trait} for @Alchemy.StackEnv[P] with fn ${method}(self) {`, `  ${trait}::${method}(self.providers())`, `}`, "")
    out.push(`///|`, `pub impl[A : ${trait}, R] ${trait} for @Alchemy.With[A, R] with fn ${method}(self) {`, `  ${trait}::${method}(self.deps())`, `}`, "")
  }
  for (const c of Object.values(model.colCaps)) {
    if (c.pkg !== pkg) continue
    block(`The \`${c.key}\` provider collection: every provider of the family, as one service.`, c.type, c.trait, c.method, `ProviderCollection "${c.key}"`)
    out.push(`///|`, `pub impl ${c.trait} for ${c.type} with fn ${c.method}(self) {`, `  @Alchemy.capability(self)`, `}`, "")
    out.push(
      `///|`,
      `/// Treat \`layer\` as the \`${c.key}\` provider collection, e.g. a layer of mock providers built with`,
      `/// \`@Alchemy.ProviderTag::succeed\` in tests. Unchecked: a resource type \`layer\` does not serve fails at`,
      `/// deploy time with \`MissingProvider\`.`,
      `///`,
      `/// - **Extension**: test helper for the typed stack environment.`,
      `pub fn[ROut, E, RIn] ${c.type}::unsafe_from_layer(layer : @Effect.Layer[ROut, E, RIn]) -> @Effect.Layer[${c.type}, E, RIn] {`,
      `  @Effect.unsafe_layer_from_js(layer)`,
      `}`,
      "",
    )
  }
  for (const fam of Object.keys(model.svcCaps)) {
    for (const c of Object.values(model.svcCaps[fam])) {
      if (c.pkg !== pkg) continue
      block(`The upstream \`${c.name}\` service.`, c.type, c.trait, c.method, `${c.origin}.${c.name}`)
    }
  }
  for (const sp of Object.values(model.selfProv)) {
    if (sp.pkg !== pkg) continue
    const pty = `@Alchemy.ProviderOf[${sp.handle}]`
    out.push(`///|`, `/// Capability proof that the provider of \`${sp.handle}\` (upstream \`Provider<...>\`) is present in \`R\`.`, `pub(open) trait ${sp.trait} {`, `  fn ${sp.method}(Self) -> @Effect.Provided[${pty}]`, `}`, "")
    out.push(`///|`, `pub impl ${sp.trait} for @Effect.Provided[${pty}] with fn ${sp.method}(self) {`, `  self`, `}`, "")
    forwarders(sp.trait, sp.method)
  }
  const seen = new Set()
  for (const ob of obligations[pkg] ?? []) {
    const t = ctx.traitOf(ob.cap)
    if (!t) continue
    const ty = ctx.ref(ob.col.pkg, ob.col.type)
    const k = `${t}|${ty}`
    if (seen.has(k)) continue
    seen.add(k)
    out.push(`///|`, `pub impl ${t} for ${ty} with fn ${ob.cap.method}(self) {`, `  @Alchemy.capability(self)`, `}`, "")
  }
  return out.length > 2 ? out.join("\n") : undefined
}

// What a provider bundle (a layer outputting a collection) also outputs: impls owed by the
// collection's package, or by the package that owns a self-provider trait.
function collectObligations(specs, ir, model) {
  const ob = {}
  for (const s of specs) {
    for (const m of ir.packages[s.mbtPkg]?.modules ?? []) {
      for (const d of m.decls) {
        const outs = (d.layerOut ?? []).map((x) => model.resolve(x, s.mbtPkg)).filter(Boolean)
        const col = outs.find((c) => c.kind === "collection")
        if (!col) continue
        for (const c of outs) {
          if (c === col || c.kind === "providerOnly" || c.kind === "collection") continue
          // Orphan rule: the impl lives with the trait or with the type. Emit it on the side of
          // the family that declares the bundle (it already depends on the other side), so no
          // import cycle appears; a same-family self-provider trait in a shard gets it in the
          // shard (shards import their root).
          const fam = model.familyOf[s.mbtPkg]
          const famOf = (p) => model.familyOf[p]
          let emitIn
          if (c.kind !== "core" && famOf(c.pkg) === famOf(col.pkg)) emitIn = c.pkg
          else if (famOf(col.pkg) === fam) emitIn = col.pkg
          else if (c.kind !== "core" && famOf(c.pkg) === fam) emitIn = c.pkg
          else continue
          ;(ob[emitIn] ??= []).push({ cap: c, col })
        }
      }
    }
  }
  return ob
}

function generatePackage(spec, shardData, envModel, prealloc, obligations) {
  const pkgDir = spec.mbtPkg
  const overlay = scanHandWrittenOverlay(pkgDir)
  const usedTypes = prealloc.usedTypes
  const usedFns = new Set(overlay.fns)
  const env = makeEnvCtx(spec.mbtPkg, envModel, usedTypes)

  // Sort non-barrel modules before `"."` / `"index"` so primary submodule exports take precedence over barrel re-exports.
  const isBarrel = (sub) => sub === "." || sub === "index"
  const modules = [...(shardData?.modules ?? [])].sort((a, b) => {
    if (isBarrel(a.subpath) && !isBarrel(b.subpath)) return 1
    if (!isBarrel(a.subpath) && isBarrel(b.subpath)) return -1
    return a.subpath.localeCompare(b.subpath)
  })

  const seenResourceTypes = new Set()
  const seenBindingIds = new Set()
  const seenRootNames = new Set()
  const seenFileSlugs = new Set(["ffi", "resources", "schemas", "services", "capabilities"])

  const files = {}
  const loaderEntries = []
  let resourceCount = 0
  let bindingCount = 0
  let declCount = 0

  for (let mi = 0; mi < modules.length; mi++) {
    const mod = modules[mi]
    const modLoaderFn = `ffi_mod_${mi}`
    let modLoaderUsed = false
    const lines = []
    lines.push(`// Generated by scripts/gen-alchemy.mjs from ${mod.importSpec} — DO NOT EDIT BY HAND.`)
    lines.push("")

    for (const d of mod.decls) {
      const rootKey = `${d.kind}:${d.name}`
      if (isBarrel(mod.subpath) && seenRootNames.has(rootKey)) continue

      if (d.kind === "resource") {
        if (seenResourceTypes.has(d.resourceType)) {
          seenRootNames.add(rootKey)
          continue
        }
        seenResourceTypes.add(d.resourceType)
        seenRootNames.add(rootKey)

        const handleType = prealloc.handles[d.resourceType]
        const resReq = d.providers?.kind === "collection"
          ? env.requirements([d.providers])
          : envModel.selfProv[d.resourceType]
            ? env.requirements([{ kind: "provider", resourceType: d.resourceType }])
            : { bounds: [], untracked: [] }
        const resR = env.genericParam("R", resReq)
        const baseCtor = prefixDeclName(spec, mod.subpath, d.name, false)
        const ctorFn = allocUnique(usedFns, baseCtor, "_resource")
        const jsonFn = allocUnique(usedFns, `${ctorFn}_json`)
        const refFn = allocUnique(usedFns, `${ctorFn}_ref`)

        const docText = cleanDoc(d.doc) || `Alchemy resource \`${d.resourceType}\`.`
        lines.push(`///|`)
        lines.push(`/// ${docText}`)
        lines.push(`#external`)
        lines.push(`pub type ${handleType}`)
        lines.push("")

        lines.push(`///|`)
        lines.push(`/// View \`${handleType}\` as a generic \`@Alchemy.Resource\`.`)
        lines.push(`///`)
        lines.push(`/// - **Upstream**: \`${mod.importSpec}.${d.name}\``)
        lines.push(`pub fn ${handleType}::as_resource(self : ${handleType}) -> @Alchemy.Resource[${handleType}] {`)
        lines.push(`  @ffi.Js::cast(@ffi.js(self))`)
        lines.push(`}`)
        lines.push("")

        lines.push(`///|`)
        lines.push(`/// Return the resource FQN.`)
        lines.push(`///`)
        lines.push(`/// - **Upstream**: \`${mod.importSpec}.${d.name}\``)
        lines.push(`pub fn ${handleType}::fqn(self : ${handleType}) -> String {`)
        lines.push(`  self.as_resource().fqn()`)
        lines.push(`}`)
        lines.push("")

        lines.push(`///|`)
        lines.push(`/// Return the resource logical ID.`)
        lines.push(`///`)
        lines.push(`/// - **Upstream**: \`${mod.importSpec}.${d.name}\``)
        lines.push(`pub fn ${handleType}::logical_id(self : ${handleType}) -> String {`)
        lines.push(`  self.as_resource().logical_id()`)
        lines.push(`}`)
        lines.push("")

        lines.push(`///|`)
        lines.push(`/// Return the resource declared props as MoonBit \`Json\`.`)
        lines.push(`///`)
        lines.push(`/// - **Upstream**: \`${mod.importSpec}.${d.name}\``)
        lines.push(`pub fn ${handleType}::props_json(self : ${handleType}) -> Json {`)
        lines.push(`  self.as_resource().props_json()`)
        lines.push(`}`)
        lines.push("")

        const usedMethods = new Set(["as_resource", "fqn", "logical_id", "props_json"])
        for (const attr of d.attrFields ?? []) {
          const mName = allocUnique(usedMethods, safeIdent(attr.name))
          const [mTy, accessor] = attrGetter(attr)
          const aDoc = (cleanDoc(attr.doc) || `Attribute \`${attr.name}\` output expression.`) + literalsDoc(attr)
          lines.push(`///|`)
          lines.push(`/// ${aDoc}`)
          lines.push(`///`)
          lines.push(`/// - **Upstream**: \`${mod.importSpec}.${d.name}.${attr.name}\``)
          lines.push(`pub fn ${handleType}::${mName}(self : ${handleType}) -> @Alchemy.Output[${mTy}, @Effect.NoEnv] {`)
          lines.push(`  self.as_resource().${accessor}(${JSON.stringify(attr.name)})`)
          lines.push(`}`)
          lines.push("")
        }

        // Constructor parameter list (required~ first, then optional?, then extra?)
        const reqRaw = (d.propsFields ?? []).filter((f) => !f.optional)
        const optRaw = (d.propsFields ?? []).filter((f) => f.optional)
        // Every declared prop becomes a labelled argument; `extra?` only carries props the IR
        // could not see (e.g. index signatures), never props it truncated.
        const chosenFields = [...reqRaw, ...optRaw]
        const usedParams = new Set(["id", "extra"])
        const paramSpecs = chosenFields.map((f) => {
          const pName = allocUnique(usedParams, safeIdent(f.name))
          return {
            jsKey: f.name,
            pName,
            optional: f.optional,
            mbtKind: f.mbtKind,
            doc: cleanDoc(f.doc),
            literals: f.literals,
          }
        })

        const sigParts = ["id : String"]
        for (const p of paramSpecs) {
          sigParts.push(`${p.pName}${p.optional ? "?" : "~"} : ${inputParamType(p.mbtKind)}`)
        }
        sigParts.push("extra? : Json")

        modLoaderUsed = true
        lines.push(`///|`)
        lines.push(`/// ${docText}`)
        lines.push(`///`)
        pushParamDocs(lines, paramSpecs)
        lines.push(`/// - **Upstream**: \`${mod.importSpec}.${d.name}\``)
        envDoc(lines, resReq)
        lines.push(`pub fn[${resR}] ${ctorFn}(`)
        for (let pi = 0; pi < sigParts.length; pi++) {
          lines.push(`  ${sigParts[pi]}${pi < sigParts.length - 1 ? "," : ""}`)
        }
        lines.push(`) -> @Effect.Effect[${handleType}, @Effect.NoError, R] {`)
        lines.push(`  let _props = @ffi.ffi_obj_new()`)
        for (const p of paramSpecs) {
          if (p.optional) {
            lines.push(`  match ${p.pName} {`)
            lines.push(`    Some(_v) => @ffi.ffi_obj_set(_props, ${JSON.stringify(p.jsKey)}, ${inputToJs("_v", p.mbtKind)})`)
            lines.push(`    None => ()`)
            lines.push(`  }`)
          } else {
            lines.push(`  @ffi.ffi_obj_set(_props, ${JSON.stringify(p.jsKey)}, ${inputToJs(p.pName, p.mbtKind)})`)
          }
        }
        lines.push(`  match extra {`)
        lines.push(`    Some(_j) => @ffi.ffi_obj_merge_json(_props, _j)`)
        lines.push(`    None => ()`)
        lines.push(`  }`)
        lines.push(`  @Effect.unsafe_from_js(@ffi.ffi_lazy_resource_create(${modLoaderFn}(), ${JSON.stringify(d.name)}, id, _props))`)
        lines.push(`}`)
        lines.push("")

        lines.push(`///|`)
        lines.push(`/// Declare resource \`${d.resourceType}\` using a raw MoonBit \`Json\` properties object.`)
        lines.push(`///`)
        lines.push(`/// - **Upstream**: \`${mod.importSpec}.${d.name}\``)
        lines.push(`pub fn[${resR}] ${jsonFn}(id : String, props : Json) -> @Effect.Effect[${handleType}, @Effect.NoError, R] {`)
        lines.push(`  @Effect.unsafe_from_js(@ffi.ffi_lazy_resource_create(${modLoaderFn}(), ${JSON.stringify(d.name)}, id, @ffi.ffi_json_to_js(props)))`)
        lines.push(`}`)
        lines.push("")

        lines.push(`///|`)
        lines.push(`/// Reference an existing \`${d.resourceType}\` resource managed in another stack or stage.`)
        lines.push(`///`)
        lines.push(`/// - **Upstream**: \`${mod.importSpec}.${d.name}.ref\``)
        lines.push(`pub fn[R] ${refFn}(id : String, stack? : String, stage? : String) -> @Effect.Effect[${handleType}, @Effect.NoError, R] {`)
        lines.push(`  @Effect.unsafe_from_js(@ffi.ffi_lazy_resource_ref(${modLoaderFn}(), ${JSON.stringify(d.name)}, id, stack, stage))`)
        lines.push(`}`)
        lines.push("")

        resourceCount++
        declCount += 4 + (d.attrFields?.length ?? 0)
        continue
      }

      if (d.kind === "binding") {
        if (seenBindingIds.has(d.serviceId)) {
          seenRootNames.add(rootKey)
          continue
        }
        seenBindingIds.add(d.serviceId)
        seenRootNames.add(rootKey)

        const baseBind = prefixDeclName(spec, mod.subpath, d.name, false)
        const bindFn = allocUnique(usedFns, baseBind, "_bind")
        const bDoc = cleanDoc(d.doc) || `Alchemy capability binding \`${d.serviceId}\`.`
        modLoaderUsed = true
        lines.push(`///|`)
        lines.push(`/// ${bDoc}`)
        lines.push(`///`)
        lines.push(`/// - **Upstream**: \`${mod.importSpec}.${d.name}\``)
        lines.push(`pub fn[A, R] ${bindFn}(resource : @Alchemy.Resource[A], data? : Json) -> @Effect.Effect[Json, @Alchemy.AlchemyError, R] {`)
        lines.push(`  let _raw : @Effect.Effect[@ffi.Js, @Effect.RawError, R] = @Effect.unsafe_from_js(@ffi.ffi_lazy_binding_call(${modLoaderFn}(), ${JSON.stringify(d.name)}, @ffi.js(resource), data))`)
        lines.push(`  @Alchemy.decode_alchemy_error(_raw).map(@ffi.ffi_js_to_json)`)
        lines.push(`}`)
        lines.push("")
        bindingCount++
        declCount++
        continue
      }

      if (d.kind === "layer_const") {
        seenRootNames.add(rootKey)
        const baseFn = prefixDeclName(spec, mod.subpath, d.name, false)
        const fnName = allocUnique(usedFns, baseFn, "_layer")
        const docText = cleanDoc(d.doc) || `Provide layer \`${d.name}\` from \`${mod.importSpec}\`.`
        modLoaderUsed = true
        lines.push(`///|`)
        lines.push(`/// ${docText}`)
        lines.push(`///`)
        lines.push(`/// - **Upstream**: \`${mod.importSpec}.${d.name}\``)
        pushChannelDocs(lines, d.tsType, "Layer")
        const lcReq = d.layerIn ? env.requirements(d.layerIn) : { bounds: [], untracked: [] }
        const lcOut = env.layerOut(d.layerOut, fnName)
        envDoc(lines, lcReq)
        lines.push(`pub fn[${env.genericParam("RIn", lcReq)}] ${fnName}() -> @Effect.Layer[${lcOut.type}, ${layerErrorType(d.tsType)}, RIn] {`)
        lines.push(`  @Effect.Layer::unsafe_from_promise(@ffi.ffi_lazy_layer_const_promise(${modLoaderFn}(), ${JSON.stringify(d.name)}))`)
        lines.push(`}`)
        lines.push("")
        lines.push(...lcOut.extra)
        declCount++
        continue
      }

      if (d.kind === "callback_fn") {
        seenRootNames.add(rootKey)
        continue
      }

      if (d.kind === "layer_fn" || d.kind === "fn") {
        seenRootNames.add(rootKey)
        const baseFn = prefixDeclName(spec, mod.subpath, d.name, false)
        const fnName = allocUnique(usedFns, baseFn)
        const rawParams = d.params ?? []
        const usedParams = new Set()
        const allParamSlots = rawParams.map((p, idx) => {
          if (p.isOmittedCallback) {
            return { isOmittedCallback: true }
          }
          return {
            isOmittedCallback: false,
            pName: allocUnique(usedParams, safeIdent(p.name || `arg_${idx}`)),
            optional: Boolean(p.optional),
            mbtKind: p.mbtKind || "Json",
            literals: p.literals,
          }
        })
        while (allParamSlots.length > 0 && allParamSlots[allParamSlots.length - 1].isOmittedCallback) {
          allParamSlots.pop()
        }
        const paramSpecs = allParamSlots.filter((p) => !p.isOmittedCallback)
        const docText = cleanDoc(d.doc) || `Invoke \`${mod.importSpec}.${d.name}\`.`
        modLoaderUsed = true
        const sigStr = paramSpecs.map((p) => `${p.pName}${p.optional ? "?" : "~"} : ${mbtParamType(p.mbtKind)}`).join(", ")
        lines.push(`///|`)
        lines.push(`/// ${docText}`)
        lines.push(`///`)
        pushParamDocs(lines, paramSpecs)
        lines.push(`/// - **Upstream**: \`${mod.importSpec}.${d.name}\``)
        pushChannelDocs(lines, d.returnType ?? d.tsType, d.kind === "layer_fn" ? "Layer" : "Effect", d.tsType)
        const [resTy, resDecode] = resultType(d)
        const fReq = env.requirements(d.kind === "layer_fn" ? d.layerIn : d.effectReq)
        const fOut = d.kind === "layer_fn" ? env.layerOut(d.layerOut, fnName) : undefined
        envDoc(lines, fReq)
        if (d.kind === "layer_fn") {
          lines.push(`pub fn[${env.genericParam("RIn", fReq)}] ${fnName}(${sigStr}) -> @Effect.Layer[${fOut.type}, ${layerErrorType(d.returnType ?? d.tsType)}, RIn] {`)
        } else {
          lines.push(`pub fn[${env.genericParam("R", fReq)}] ${fnName}(${sigStr}) -> @Effect.Effect[${resTy}, @Alchemy.AlchemyError, R] {`)
        }
        if (allParamSlots.length === 0) {
          lines.push(`  let _args : FixedArray[@ffi.Js] = []`)
        } else {
          lines.push(`  let _args : FixedArray[@ffi.Js] = [`)
          for (let pi = 0; pi < allParamSlots.length; pi++) {
            const p = allParamSlots[pi]
            const expr = p.isOmittedCallback
              ? `@ffi.ffi_undefined()`
              : p.optional
                ? `match ${p.pName} { Some(_v) => ${exprFromMbtToJs("_v", p.mbtKind)}; None => @ffi.ffi_undefined() }`
                : exprFromMbtToJs(p.pName, p.mbtKind)
            lines.push(`    ${expr}${pi < allParamSlots.length - 1 ? "," : ""}`)
          }
          lines.push(`  ]`)
        }
        const hasArgs = allParamSlots.length > 0 ? "true" : "false"
        if (d.kind === "layer_fn") {
          lines.push(`  @Effect.Layer::unsafe_from_promise(@ffi.ffi_lazy_layer_call_promise(${modLoaderFn}(), ${JSON.stringify(d.name)}, _args, ${hasArgs}))`)
        } else {
          const retKindInt = d.retKind === "effect" ? 0 : d.retKind === "promise" ? 1 : 2
          lines.push(`  let _raw : @Effect.Effect[@ffi.Js, @Effect.RawError, R] = @Effect.unsafe_from_js(@ffi.ffi_lazy_fn_call(${modLoaderFn}(), ${JSON.stringify(d.name)}, _args, ${hasArgs}, ${retKindInt}))`)
          lines.push(`  @Alchemy.decode_alchemy_error(_raw).map(${resDecode})`)
        }
        lines.push(`}`)
        lines.push("")
        if (fOut) lines.push(...fOut.extra)
        declCount++
        continue
      }

      if (d.kind === "class_or_error") {
        if (!isErrorClassDecl(d)) continue
        seenRootNames.add(rootKey)
        const baseFn = prefixDeclName(spec, mod.subpath, `is_${d.name}`, false)
        const fnName = allocUnique(usedFns, baseFn)
        const docText = cleanDoc(d.doc) || `Return \`true\` when an \`AlchemyError\` matches upstream error \`${d.name}\`.`
        lines.push(`///|`)
        lines.push(`/// ${docText}`)
        lines.push(`///`)
        lines.push(`/// - **Upstream**: \`${mod.importSpec}.${d.name}\``)
        lines.push(`pub fn ${fnName}(err : @Alchemy.AlchemyError) -> Bool {`)
        lines.push(`  err.tag() == ${JSON.stringify(d.name)}`)
        lines.push(`}`)
        lines.push("")
        declCount++
        continue
      }

      if (d.kind === "config" || d.kind === "reference" || d.kind === "value") {
        if (isNamespaceReexportValue(d)) continue
        seenRootNames.add(rootKey)
        const baseFn = prefixDeclName(spec, mod.subpath, d.name, false)
        const fnName = allocUnique(usedFns, baseFn)
        const docText = cleanDoc(d.doc) || `Read exported value/config \`${d.name}\` from \`${mod.importSpec}\`.`
        modLoaderUsed = true
        lines.push(`///|`)
        lines.push(`/// ${docText}`)
        lines.push(`///`)
        lines.push(`/// - **Upstream**: \`${mod.importSpec}.${d.name}\``)
        lines.push(`pub fn[R] ${fnName}() -> @Effect.Effect[Json, @Alchemy.AlchemyError, R] {`)
        lines.push(`  let _raw : @Effect.Effect[@ffi.Js, @Effect.RawError, R] = @Effect.unsafe_from_js(@ffi.ffi_lazy_const_get(${modLoaderFn}(), ${JSON.stringify(d.name)}))`)
        lines.push(`  @Alchemy.decode_alchemy_error(_raw).map(@ffi.ffi_js_to_json)`)
        lines.push(`}`)
        lines.push("")
        declCount++
      }
    }

    if (lines.length > 2) {
      let slug = mod.subpath === "." ? "root" : snake(mod.subpath)
      if (!slug) slug = `mod_${mi}`
      slug = allocUnique(seenFileSlugs, slug)
      files[`${slug}.generated.mbt`] = lines.join("\n")
    }
    if (modLoaderUsed) {
      loaderEntries.push({ fnName: modLoaderFn, importSpec: mod.importSpec })
    }
  }

  const ffiLines = [`// Lazy ES module loaders generated for ${spec.mbtPkg} (${spec.npmPkg}) — DO NOT EDIT BY HAND.`, ""]
  for (const l of loaderEntries) {
    ffiLines.push(`///|`)
    ffiLines.push(`extern "js" fn ${l.fnName}() -> @ffi.Js =`)
    ffiLines.push(`  #| () => () => import(${JSON.stringify(l.importSpec)})`)
    ffiLines.push("")
  }
  files["ffi.generated.mbt"] = ffiLines.join("\n")
  const capFile = capabilityFile(spec.mbtPkg, envModel, env, obligations)
  if (capFile) files["capabilities.generated.mbt"] = capFile

  return { pkgDir, files, resourceCount, bindingCount, declCount, imports: env.imports }
}

const cachedIrPath = "_build/tsrs-ir.json"
const ir = existsSync(cachedIrPath)
  ? JSON.parse(readFileSync(cachedIrPath, "utf8"))
  : await loadAlchemyIR()

const targetSpecs =
  requestedPkgs.length > 0
    ? GENERATED_PACKAGE_SPECS.filter((s) => requestedPkgs.includes(s.mbtPkg))
    : GENERATED_PACKAGE_SPECS

if (targetSpecs.length === 0) {
  console.error("gen-alchemy: no matching packages")
  process.exit(1)
}

const pendingFiles = {}
const expectedByPkg = {}
const pkgStats = {}

// Environment model over every package (targets reference capabilities owned elsewhere).
const preallocByPkg = {}
const allHandles = {}
for (const spec of GENERATED_PACKAGE_SPECS) {
  const usedTypes = new Set(scanHandWrittenOverlay(spec.mbtPkg).types)
  const handles = preallocHandles(spec, ir.packages[spec.mbtPkg], usedTypes)
  preallocByPkg[spec.mbtPkg] = { usedTypes, handles }
  for (const [rt, h] of Object.entries(handles)) allHandles[rt] ??= { pkg: spec.mbtPkg, handle: h }
}
const envModel = buildEnvModel(
  GENERATED_PACKAGE_SPECS,
  ir,
  allHandles,
  Object.fromEntries(Object.entries(preallocByPkg).map(([k, v]) => [k, v.usedTypes])),
)
envModel.handlesByPkg = Object.fromEntries(Object.entries(preallocByPkg).map(([k, v]) => [k, v.handles]))
const obligations = collectObligations(GENERATED_PACKAGE_SPECS, ir, envModel)

for (const spec of targetSpecs) {
  const shardData = ir.packages[spec.mbtPkg]
  const res = generatePackage(spec, shardData, envModel, preallocByPkg[spec.mbtPkg], obligations)
  expectedByPkg[spec.mbtPkg] = new Set()
  pkgStats[spec.mbtPkg] = res
  for (const [fName, content] of Object.entries(res.files)) {
    const outPath = join(spec.mbtPkg, fName)
    pendingFiles[outPath] = content
    expectedByPkg[spec.mbtPkg].add(fName)
  }
}

const formatted = formatWithMoonfmt(pendingFiles)
let stale = 0
let written = 0

const moonPkgTemplate = (mbtPkg) => `// Generated Alchemy binding package ${mbtPkg}.

import {
  "opraying/alchemy/Alchemy",
  "opraying/alchemy/internal/ffi",
  "opraying/effect/Effect",
${[...(pkgStats[mbtPkg]?.imports ?? [])].sort().map((i) => `  "${i}",\n`).join("")}}

import {
  "opraying/alchemy/Async",
  "opraying/alchemy/Engine",
  "opraying/alchemy/State",
  "moonbitlang/core/async",
} for "test"

supported_targets = "js"

warnings = "-unused_value-unused_constructor-unused_field-missing_priv-unused_package-unused_trait_bound"

options(
  "allow-experimental-packages": [ "moonbitlang/core/async" ],
)
`

for (const spec of targetSpecs) {
  const pkgDir = spec.mbtPkg
  const moonPkgPath = join(pkgDir, "moon.pkg")
  const desiredPkg = moonPkgTemplate(pkgDir)

  if (!checkMode && !dryRun) {
    mkdirSync(pkgDir, { recursive: true })
    const curPkg = existsSync(moonPkgPath) ? readFileSync(moonPkgPath, "utf8") : undefined
    if (curPkg !== desiredPkg) {
      writeFileSync(moonPkgPath, desiredPkg)
      written++
    }
  } else if (checkMode) {
    if (!existsSync(moonPkgPath) || readFileSync(moonPkgPath, "utf8") !== desiredPkg) {
      console.error(`gen-alchemy: ${moonPkgPath} is out of date`)
      stale++
    }
  }
}

function writeGenerated(outPath, content) {
  const genPath = join("generated", outPath)
  mkdirSync(dirname(genPath), { recursive: true })
  writeFileSync(genPath, content)
  const relTarget = relative(dirname(outPath), genPath)
  try {
    const st = lstatSync(outPath)
    if (st.isSymbolicLink() && readlinkSync(outPath) === relTarget) return
    unlinkSync(outPath)
  } catch {}
  mkdirSync(dirname(outPath), { recursive: true })
  symlinkSync(relTarget, outPath)
}

function removeGenerated(stalePath) {
  try { unlinkSync(stalePath) } catch {}
  try { unlinkSync(join("generated", stalePath)) } catch {}
}

for (const [outPath, content] of Object.entries(formatted)) {
  const cur = existsSync(outPath) ? readFileSync(outPath, "utf8") : undefined
  if (checkMode) {
    if (cur !== content) {
      console.error(`gen-alchemy: ${outPath} is out of date`)
      stale++
    }
  } else if (!dryRun && cur !== content) {
    writeGenerated(outPath, content)
    written++
  }
}

for (const pkgName of Object.keys(expectedByPkg)) {
  if (!existsSync(pkgName)) continue
  const expected = expectedByPkg[pkgName]
  for (const f of readdirSync(pkgName)) {
    if (!f.endsWith(".generated.mbt") || EXTERNAL_GENERATED_FILES.has(f)) continue
    if (!expected.has(f)) {
      const p = join(pkgName, f)
      if (checkMode) {
        console.error(`gen-alchemy: stale generated file ${p}`)
        stale++
      } else if (!dryRun) {
        removeGenerated(p)
        written++
      }
    }
  }
}

if (checkMode) {
  if (stale > 0) {
    console.error(`gen-alchemy --check: ${stale} file(s) out of date`)
    process.exit(1)
  }
  console.log(`gen-alchemy --check: all ${targetSpecs.length} package(s) up to date`)
} else {
  let totRes = 0
  let totBind = 0
  let totDecl = 0
  for (const s of Object.values(pkgStats)) {
    totRes += s.resourceCount
    totBind += s.bindingCount
    totDecl += s.declCount
  }
  console.log(`gen-alchemy: ${targetSpecs.length} pkg(s), ${totRes} resources, ${totBind} bindings, ${totDecl} decls (written=${written})`)
}