#!/usr/bin/env node
// Emit TypeScript declarations (.d.ts) for an exported MoonBit + Effect + Alchemy module.
// Usage: gen-dts.mjs <package-dir> <output.d.ts> <export>...
import { readdirSync, readFileSync, writeFileSync } from "node:fs"
import { basename, join } from "node:path"

const [, , pkgDir, outFile, ...exported] = process.argv
if (!pkgDir || !outFile || exported.length === 0) {
  console.error("usage: gen-dts.mjs <package-dir> <output.d.ts> <export>...")
  process.exit(2)
}
const die = (message) => {
  console.error("gen-dts: " + message)
  process.exit(1)
}
let mbti
try {
  mbti = readFileSync(join(pkgDir, "pkg.generated.mbti"), "utf8")
} catch {
  die("no pkg.generated.mbti in " + pkgDir + " — run `moon info --target js` first")
}
const sources = readdirSync(pkgDir)
  .filter((f) => f.endsWith(".mbt") && !f.endsWith("_test.mbt"))
  .map((f) => readFileSync(join(pkgDir, f), "utf8"))
  .join("\n")

function parseType(raw) {
  const src = raw.trim()
  let i = 0
  const skip = () => {
    while (i < src.length && (src[i] === " " || src[i] === "\t")) i++
  }
  const ident = () => {
    const m = src.slice(i).match(/^@?[\w./]+/)
    if (!m) die("cannot read type \"" + src + "\" at " + i)
    i += m[0].length
    return m[0]
  }
  function type() {
    skip()
    if (src[i] === "(") {
      i++
      const items = []
      skip()
      if (src[i] !== ")") {
        items.push(type())
        skip()
        while (src[i] === ",") {
          i++
          items.push(type())
          skip()
        }
      }
      if (src[i++] !== ")") die("unclosed \"(\" in \"" + src + "\"")
      skip()
      if (src.slice(i, i + 2) === "->") {
        i += 2
        return postfix({ kind: "fn", params: items, ret: type() })
      }
      return postfix({ kind: "tuple", items })
    }
    const name = ident()
    skip()
    const args = []
    if (src[i] === "[") {
      i++
      skip()
      if (src[i] !== "]") {
        args.push(type())
        skip()
        while (src[i] === ",") {
          i++
          args.push(type())
          skip()
        }
      }
      if (src[i++] !== "]") die("unclosed \"[\" in \"" + src + "\"")
    }
    return postfix({ kind: "named", name, args })
  }
  function postfix(t) {
    skip()
    if (src[i] === "?") {
      i++
      return postfix({ kind: "option", item: t })
    }
    return t
  }
  const t = type()
  return { type: t, rest: src.slice(i) }
}

function splitTop(src) {
  const out = []
  let depth = 0
  let cur = ""
  for (const ch of src) {
    if ("([{".includes(ch)) depth++
    if (")]}".includes(ch)) depth--
    if (ch === "," && depth === 0) {
      out.push(cur.trim())
      cur = ""
    } else cur += ch
  }
  if (cur.trim()) out.push(cur.trim())
  return out
}

const structs = new Map()
for (const m of mbti.matchAll(/^pub(?:\(all\))? struct (\w+) \{\n([\s\S]*?)^\}/gm)) {
  const fields = m[2].split("\n").map((l) => l.trim()).filter((l) => l && !l.startsWith("//"))
    .map((l) => /^(?:mut )?(\w+) : (.*)$/.exec(l)).filter(Boolean)
    .map((f) => ({ name: f[1], type: parseType(f[2]).type }))
  structs.set(m[1], fields)
}
const suberrors = new Map()
for (const m of mbti.matchAll(/^pub(?:\(all\))? suberror (\w+) \{\n([\s\S]*?)^\}/gm)) {
  const ctors = m[2].split("\n").map((l) => l.trim()).filter(Boolean).map((l) => {
    const c = /^(\w+)(?:\((.*)\))?$/.exec(l)
    const fields = c[2] ? splitTop(c[2]).map((f) => {
      const labeled = /^(\w+)~ : (.*)$/.exec(f)
      return labeled ? { label: labeled[1], type: parseType(labeled[2]).type } : { label: undefined, type: parseType(f).type }
    }) : []
    return { name: c[1], fields }
  })
  suberrors.set(m[1], ctors)
}

function paramNames(fn) {
  const at = new RegExp(`^pub fn ${fn}\\(`, "m").exec(sources)
  if (!at) return []
  let i = at.index + at[0].length
  let depth = 1
  let body = ""
  while (i < sources.length && depth > 0) {
    const ch = sources[i++]
    if ("([".includes(ch)) depth++
    if (")]".includes(ch)) depth--
    if (depth > 0) body += ch
  }
  return splitTop(body).map((p) => /^(\w+)[~?]?\s*:/.exec(p)?.[1])
}

const primitives = {
  Int: "number", Int32: "number", UInt: "number", UInt32: "number", Int16: "number",
  UInt16: "number", Byte: "number", Double: "number", Float: "number", Char: "number",
  Int64: "bigint", UInt64: "bigint", String: "string", Bool: "boolean", Unit: "void",
  Bytes: "Uint8Array",
}
const imports = new Map()
const use = (name, module) => {
  imports.set(name, module)
  return name
}
const knownServices = {
  "@Effect.Scope": () => use("Scope", "effect/Scope") + ".Scope",
  "@Alchemy.StackSpec": () => use("Stack", "alchemy/Stack") + ".StackSpec",
  "@State.State": () => use("State", "alchemy/State") + ".State",
  "@Secrets.Secrets": () => use("Secrets", "alchemy/Secrets") + ".Secrets",
  "@Auth.AuthProviders": () => use("Auth", "alchemy/Auth") + ".AuthProviders",
  "@Command.CommandExecutor": () => use("Command", "alchemy/Command") + ".CommandExecutor",
  "@Dns.DnsAdapter": () => use("DNS", "alchemy/DNS") + ".DnsAdapter",
}
const opaque = new Set()
const dataTypes = new Set()
const tagged = new Set()
const taggedPlain = new Set()
const short = (name) => name.replace(/^@[\w./]+\./, "")
const is = (t, qualified) => t.kind === "named" && t.name === qualified
const provided = (t) => (is(t, "@Effect.Provided") ? t.args[0] : undefined)

function serviceId(t) {
  const known = knownServices[t.name]
  if (known) return known()
  const name = short(t.name)
  opaque.add(name)
  return name
}

function env(t) {
  if (t.kind !== "named") die("an environment must be a named type")
  if (is(t, "@Effect.NoEnv")) return "never"
  if (is(t, "@Effect.ScopeOnly")) return knownServices["@Effect.Scope"]()
  const single = provided(t)
  if (single) return serviceId(single)
  const fields = structs.get(t.name)
  if (!fields || fields.length === 0 || !fields.every((f) => provided(f.type))) {
    die("the environment " + t.name + " is not a pub struct of @Effect.Provided[S] fields")
  }
  return [...new Set(fields.map((f) => serviceId(provided(f.type))))].join(" | ")
}

function error(t) {
  if (is(t, "@Effect.NoError")) return "never"
  if (is(t, "@Interop.JsError") || is(t, "Error")) return "unknown"
  if (is(t, "@Interop.Tagged") || is(t, "@Interop.TaggedPlain")) {
    const name = short(t.args[0].name)
    if (!suberrors.has(name)) die(t.name + "[" + name + "]: not a pub suberror")
    if (is(t, "@Interop.TaggedPlain")) {
      taggedPlain.add(name)
      return "Plain" + name
    }
    tagged.add(name)
    opaque.add(name)
    return "Tagged" + name
  }
  return ts(t)
}

function ts(t) {
  switch (t.kind) {
    case "fn":
      return "(" + t.params.map((p, n) => "_" + n + ": " + ts(p)).join(", ") + ") => " + ts(t.ret)
    case "tuple":
      return "{ " + t.items.map((p, n) => "readonly _" + n + ": " + ts(p)).join("; ") + " }"
    case "option": {
      const inner = ts(t.item)
      const boxed = t.item.kind === "option" || (t.item.kind === "named" && ["Double", "Float", "Unit", "Int64", "UInt64"].includes(t.item.name))
      if (boxed) die("boxed option cannot be exported directly")
      return inner + " | undefined"
    }
    case "named": {
      const args = t.args
      switch (t.name) {
        case "@Effect.Effect":
          return use("Effect", "effect/Effect") + ".Effect<" + ts(args[0]) + ", " + error(args[1]) + ", " + env(args[2]) + ">"
        case "@Effect.Layer":
          return use("Layer", "effect/Layer") + ".Layer<" + env(args[0]) + ", " + error(args[1]) + ", " + env(args[2]) + ">"
        case "@Schema.Schema":
          return use("Schema", "effect/Schema") + ".Codec<" + ts(args[0]) + ", " + ts(args[1]) + ">"
        case "@Alchemy.ConfiguredStack":
          return use("Stack", "alchemy/Stack") + ".ConfiguredStack<" + ts(args[0]) + ">"
        case "@Alchemy.Resource":
          return use("Resource", "alchemy/Resource") + ".Resource<" + ts(args[0]) + ">"
        case "@Alchemy.Output":
          return use("Output", "alchemy/Output") + ".Output<" + ts(args[0]) + ", " + env(args[1]) + ">"
        case "Json":
        case "@Interop.JsError":
        case "@Effect.Defect":
        case "@Schema.Unknown":
        case "@Schema.Wire":
          return "unknown"
        case "@Interop.Tagged":
        case "@Interop.TaggedPlain":
          return error(t)
      }
      if (knownServices[t.name]) return knownServices[t.name]()
      const name = short(t.name)
      if (name === "FixedArray") return "Array<" + ts(args[0]) + ">"
      if (name === "Array" && !t.name.startsWith("@")) die("Array[T] cannot be exported directly: use FixedArray[T]")
      if (primitives[name] && args.length === 0) return primitives[name]
      const fields = t.name.startsWith("@") ? undefined : structs.get(name)
      if (fields && fields.length > 0 && !fields.some((f) => provided(f.type)) && args.length === 0) {
        dataTypes.add(name)
        return name
      }
      opaque.add(name)
      return args.length ? name + "<" + args.map((x) => ts(x)).join(", ") + ">" : name
    }
  }
}

const fns = []
for (const name of exported) {
  const m = mbti.match(new RegExp(`^pub (async )?fn(\\[[^\\]]*\\])? ${name}\\((.*)\\) -> (.*)$`, "m"))
  if (!m) die(`export "${name}" is not a pub fn of ${pkgDir}`)
  if (m[1] || m[2]) die(`export "${name}" is async or generic; export a monomorphic function`)
  const names = paramNames(name)
  const params = splitTop(m[3]).map((p, n) => ({
    name: names[n] ?? /^(\w+)[~?] : /.exec(p)?.[1] ?? `_${n}`,
    type: parseType(p.replace(/^\w+[~?]? : /, "")).type,
  }))
  const parsed = parseType(m[4])
  fns.push({ name, params, ret: parsed.type, raises: /^\s*raise/.test(parsed.rest) })
}

const body = fns.map((f) => {
  const ret = ts(f.ret)
  const out = f.raises ? `MoonBitResult<${ret}>` : ret
  return `export declare function ${f.name}(${f.params.map((p) => `${p.name}: ${ts(p.type)}`).join(", ")}): ${out}`
})

const reservedLabel = /^(_\d+|\$tag|_tag|toJSON|constructor|__proto__|then|toString|valueOf)$/
function taggedMembers(name) {
  const ctors = suberrors.get(name)
  const impl = new RegExp(`impl @Interop\\.TaggedError for ${name} with (?:fn )?error_tag\\([^)]*\\) \\{([\\s\\S]*?)\\n\\}`).exec(sources)
  if (!impl) die(`${name}: cannot find TaggedError impl`)
  return ctors.map((c) => {
    if (c.fields.some((f) => f.label === undefined)) die(`${name}::${c.name}: payload fields must be labelled`)
    for (const f of c.fields) if (reservedLabel.test(f.label)) die(`${name}::${c.name}: reserved label "${f.label}"`)
    const arm = new RegExp(`\\b${c.name}\\b(?:\\([^)]*\\))?\\s*=>\\s*@Interop\\.ErrorTag::new\\(\\s*"([^"]*)"\\s*(?:,\\s*fields=\\[([^\\]]*)\\]\\s*,?\\s*)?\\)`).exec(impl[1])
    if (!arm) die(`${name}::${c.name}: missing ErrorTag::new arm`)
    const fields = arm[2] ? [...arm[2].matchAll(/"([^"]*)"/g)].map((x) => x[1]) : []
    const labels = c.fields.map((f) => f.label)
    if (arm[1] !== c.name || fields.join(",") !== labels.join(",")) die(`${name}::${c.name}: tag/field mismatch`)
    return `{ ${[`readonly _tag: "${c.name}"`, ...c.fields.map((f) => `readonly ${f.label}: ${ts(f.type)}`)].join("; ")} }`
  })
}

const plainDecls = [...new Set([...tagged, ...taggedPlain])].sort().map((name) =>
  `export type Plain${name} =\n${taggedMembers(name).map((m) => "  | " + m).join("\n")}`
)
const taggedDecls = [...tagged].sort().map((name) =>
  `export type Tagged${name} =\n${taggedMembers(name).map((m) => `  | (${name} & ${m} & { toJSON(): Extract<Plain${name}, { readonly _tag: ${/_tag: ("[^"]*")/.exec(m)[1]} }> })`).join("\n")}`
)
const dataDecls = []
const emitted = new Set()
for (let grew = true; grew;) {
  grew = false
  for (const name of [...dataTypes].sort()) {
    if (emitted.has(name)) continue
    emitted.add(name)
    grew = true
    dataDecls.push(`export interface ${name} { ${structs.get(name).map((f) => `readonly ${f.name}: ${ts(f.type)}`).join("; ")} }`)
  }
}
const brands = [...opaque].filter((n) => !dataTypes.has(n)).sort().map((n) =>
  `export interface ${n} { readonly [brand]: "${n}" }`
)

const out = [
  "// Generated by scripts/gen-dts.mjs from " + basename(pkgDir) + "/pkg.generated.mbti. Do not edit.",
  [...imports].sort().map(([name, module]) => `import type * as ${name} from "${module}"`).join("\n"),
  brands.length ? "declare const brand: unique symbol" : "",
  fns.some((f) => f.raises) ? "export type MoonBitResult<T> = { readonly $tag: 1; readonly _0: T } | { readonly $tag: 0; readonly _0: unknown }" : "",
  ...dataDecls,
  ...brands,
  ...plainDecls,
  ...taggedDecls,
  ...body,
].filter(Boolean).join("\n\n") + "\n"
writeFileSync(outFile, out)
console.log("gen-dts: " + outFile + " (" + fns.length + " exports)")
