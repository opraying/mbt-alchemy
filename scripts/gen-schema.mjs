#!/usr/bin/env node
// Derive Effect schemas (`opraying/effect/Schema`) for MoonBit types marked with `/// @schema`.
// Usage: gen-schema.mjs <package-dir> [--check]
import { spawnSync } from "node:child_process"
import { existsSync, mkdtempSync, readdirSync, readFileSync, rmSync, writeFileSync } from "node:fs"
import { tmpdir } from "node:os"
import { join } from "node:path"

const args = process.argv.slice(2)
const check = args.includes("--check")
const pkgDir = args.find((a) => !a.startsWith("--"))
if (!pkgDir) {
  console.error("usage: gen-schema.mjs <package-dir> [--check]")
  process.exit(2)
}
const fail = (message) => {
  console.error("gen-schema: " + message)
  process.exit(1)
}
const outFile = join(pkgDir, "schemas.generated.mbt")
const files = readdirSync(pkgDir).filter((f) => f.endsWith(".mbt") && !f.endsWith("_test.mbt") && !f.endsWith(".generated.mbt")).sort()
const pkg = readFileSync(join(pkgDir, "moon.pkg"), "utf8")
if (!/"[^"]*\/Schema"/.test(pkg)) fail(pkgDir + "/moon.pkg must import the Schema package (\"opraying/effect/Schema\")")
const hasInterop = /"[^"]*\/Interop"/.test(pkg)

const snake = (s) => s.replace(/([a-z0-9])([A-Z])/g, "$1_$2").toLowerCase()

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
const keyOf = (line) => /^\/\/\/ @schema\.key "([^"]+)"$/.exec(line.trim())?.[1]

const decls = []
for (const file of files) {
  const text = readFileSync(join(pkgDir, file), "utf8")
  for (const block of text.split(/^\/\/\/\|$/m)) {
    const lines = block.split("\n")
    const at = lines.findIndex((l) => /^(?:pub(?:\(all\))? |priv )?(?:struct|enum|suberror) \w+/.test(l))
    if (at < 0) continue
    if (!lines.slice(0, at).some((l) => l.trim() === "/// @schema")) continue
    const head = /^(pub(?:\(all\))? |priv )?(struct|enum|suberror) (\w+)(\[.*\])? \{$/.exec(lines[at])
    if (!head) fail(file + ": cannot read the declaration \"" + lines[at] + "\"")
    if (head[4]) fail(file + ": " + head[3] + " is generic; @schema needs a concrete type")
    const end = lines.findIndex((l, i) => i > at && l === "}")
    const body = lines.slice(at + 1, end)
    const decl = { name: head[3], kind: head[2], isPub: (head[1] ?? "").startsWith("pub"), file, members: [] }
    let key
    let pending = ""
    for (const raw of body) {
      const line = raw.trim()
      if (!line) continue
      if (keyOf(line)) {
        key = keyOf(line)
        continue
      }
      if (line.startsWith("//")) continue
      if (decl.kind === "struct") {
        const f = /^(?:priv )?(?:mut )?(\w+) : (.+?),?$/.exec(line)
        if (!f) fail(file + ": cannot read the field \"" + line + "\" of " + decl.name)
        decl.members.push({ name: f[1], type: f[2], key: key ?? f[1] })
        key = undefined
      } else {
        pending += (pending ? " " : "") + line
        const depth = [...pending].reduce((d, ch) => d + (ch === "(" ? 1 : ch === ")" ? -1 : 0), 0)
        if (depth > 0) continue
        const c = /^(\w+)(?:\((.*)\))?$/.exec(pending)
        if (!c) fail(file + ": cannot read the constructor \"" + pending + "\" of " + decl.name)
        const fields = c[2] ? splitTop(c[2]).map((a) => {
          const labelled = /^(\w+)~ : (.+)$/.exec(a)
          if (!labelled) fail(file + ": " + decl.name + "::" + c[1] + " requires labelled payloads")
          return { name: labelled[1], type: labelled[2], key: labelled[1] }
        }) : []
        decl.members.push({ name: c[1], key: key ?? c[1], fields })
        key = undefined
        pending = ""
      }
    }
    decls.push(decl)
  }
}
if (decls.length === 0) fail("no \"/// @schema\" struct, enum, or suberror in " + pkgDir)
const derived = new Map(decls.map((d) => [d.name, d]))

function schemaOf(type, where) {
  const t = type.trim()
  if (t.endsWith("?")) return "@Schema.nullable(" + schemaOf(t.slice(0, -1), where) + ")"
  if (t.startsWith("(") && t.endsWith(")")) {
    const items = splitTop(t.slice(1, -1))
    if (items.length >= 2 && items.length <= 4) {
      return "@Schema.tuple" + items.length + "(" + items.map((x) => schemaOf(x, where)).join(", ") + ")"
    }
    fail(where + ": tuple schema supports 2 to 4 elements")
  }
  const generic = /^(\w+)\[(.+)\]$/.exec(t)
  if (generic?.[1] === "FixedArray") return "@Schema.array(" + schemaOf(generic[2], where) + ")"
  if (generic?.[1] === "Array") return "@Schema.array_of(" + schemaOf(generic[2], where) + ")"
  if (generic?.[1] === "Map") {
    const kv = splitTop(generic[2])
    if (kv.length === 2 && kv[0] === "String") return "@Schema.record_map(" + schemaOf(kv[1], where) + ")"
    fail(where + ": Map schema requires String keys")
  }
  switch (t) {
    case "Int": case "Int32": return "@Schema.int()"
    case "Int64": return "@Schema.int64()"
    case "Double": return "@Schema.number()"
    case "String": return "@Schema.string()"
    case "Bool": return "@Schema.bool()"
    case "Bytes": return "@Schema.bytes_base64()"
    case "Json": return "@Schema.json()"
    case "@Schema.Unknown": return "@Schema.unknown()"
  }
  if (derived.has(t)) return snake(t) + "_schema()"
  fail(where + ": no schema for type " + t)
}
const optional = (type) => (type.trim().endsWith("?") ? type.trim().slice(0, -1) : undefined)

const blocks = []
for (const d of decls) {
  const vis = d.isPub ? "pub " : ""
  const head = vis + "fn " + snake(d.name) + "_schema() -> @Schema.Schema[" + d.name + ", @Schema.Wire] {"
  if (d.kind === "struct") {
    if (d.members.length === 0 || d.members.length > 12) fail(d.name + ": struct needs 1 to 12 fields")
    const fields = d.members.map((f) => {
      const inner = optional(f.type)
      const where = d.name + "." + f.name
      return inner !== undefined
        ? "    @Schema.optional_field(\"" + f.key + "\", " + schemaOf(inner, where) + ", fn(v : " + d.name + ") { v." + f.name + " }),"
        : "    @Schema.field(\"" + f.key + "\", " + schemaOf(f.type, where) + ", fn(v : " + d.name + ") { v." + f.name + " }),"
    })
    blocks.push("/// The schema of `" + d.name + "` (" + d.file + ").\n///\n/// - **Extension**: Derived schema in `opraying/alchemy`.\n" + head + "\n  @Schema.struct" + d.members.length + "(\n    fn(" + d.members.map((_, i) => "a" + i).join(", ") + ") { " + d.name + "::{ " + d.members.map((f, i) => f.name + ": a" + i).join(", ") + " } },\n" + fields.join("\n") + "\n  )\n}")
  } else {
    const single = d.members.length === 1
    const qualifyCtor = (cname) => (d.kind === "suberror" ? cname : d.name + "::" + cname)
    const variants = d.members.map((c) => {
      const ctor = qualifyCtor(c.name)
      if (c.fields.length === 0) return "    @Schema.variant0(\"" + c.key + "\", " + ctor + ", fn(v : " + d.name + ") { v is " + ctor + " }),"
      if (c.fields.length > 6) fail(d.name + "::" + c.name + ": max 6 payload fields")
      const names = c.fields.map((f) => f.name)
      const payload = names.length === 1 ? names[0] : "(" + names.join(", ") + ")"
      const project = "fn(v : " + d.name + ") {\n        match v {\n          " + ctor + "(" + names.map((n) => n + "~").join(", ") + ") => Some(" + payload + ")" + (single ? "" : "\n          _ => None") + "\n        }\n      }"
      const slots = c.fields.map((f) => {
        const inner = optional(f.type)
        const where = d.name + "::" + c.name + "." + f.name
        return inner !== undefined
          ? "      @Schema.optional_slot(\"" + f.key + "\", " + schemaOf(inner, where) + "),"
          : "      @Schema.slot(\"" + f.key + "\", " + schemaOf(f.type, where) + "),"
      })
      return "    @Schema.variant" + c.fields.length + "(\n      \"" + c.key + "\",\n      fn(" + names.map((_, i) => "a" + i).join(", ") + ") { " + ctor + "(" + names.map((n, i) => n + "=a" + i).join(", ") + ") },\n      " + project + ",\n" + slots.join("\n") + "\n    ),"
    })
    blocks.push("/// The schema of `" + d.name + "` (" + d.file + ").\n///\n/// - **Extension**: Derived schema in `opraying/alchemy`.\n" + head + "\n  @Schema.tagged_union([\n" + variants.join("\n") + "\n  ])\n}")
    if (d.kind === "suberror" && d.isPub && hasInterop) {
      const arms = d.members.map((c) => {
        if (c.fields.length === 0) return "    " + c.name + " => @Interop.ErrorTag::new(\"" + c.key + "\")"
        const pats = c.fields.map((f) => f.name + "=_").join(", ")
        const fkeys = c.fields.map((f) => "\"" + f.key + "\"").join(", ")
        return "    " + c.name + "(" + pats + ") => @Interop.ErrorTag::new(\"" + c.key + "\", fields=[" + fkeys + "])"
      })
      blocks.push("pub impl @Interop.TaggedError for " + d.name + " with fn error_tag(self) {\n  match self {\n" + arms.join("\n") + "\n  }\n}\n\n///|\npub extend " + d.name + " with @Interop.TaggedError::{error_tag}")
    }
  }
}

function formatted(text) {
  const dir = mkdtempSync(join(tmpdir(), "gen-schema-"))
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
const text = formatted("// Generated by scripts/gen-schema.mjs from the \"/// @schema\" types of this package. Do not edit.\n\n" + blocks.map((b) => "///|\n" + b + "\n").join("\n"))
if (check) {
  const current = existsSync(outFile) ? readFileSync(outFile, "utf8") : ""
  if (current !== text) fail(outFile + " is out of date (run without --check)")
  console.log("gen-schema: " + outFile + " is up to date")
} else {
  const current = existsSync(outFile) ? readFileSync(outFile, "utf8") : undefined
  if (current !== text) {
    writeFileSync(outFile, text)
    console.log("gen-schema: " + outFile + " (" + decls.length + " schema(s))")
  } else {
    console.log("gen-schema: " + outFile + " unchanged")
  }
}
