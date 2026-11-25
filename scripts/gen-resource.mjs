#!/usr/bin/env node
// Derive typed Alchemy ResourceClass constructors & JSON encoders for MoonBit
// props structs marked with `/// @resource "Namespace.Type"` (.mbt -> resources.generated.mbt).
//
// Example:
//   /// @resource "Custom.Bucket"
//   pub(all) struct CustomBucketProps {
//     name : String
//     /// @key "versioningEnabled"
//     versioning : Bool?
//   }
//
// Usage: node scripts/gen-resource.mjs <package-dir> [--check]
import { spawnSync } from "node:child_process"
import { existsSync, mkdtempSync, readdirSync, readFileSync, rmSync, writeFileSync } from "node:fs"
import { tmpdir } from "node:os"
import { join } from "node:path"

const args = process.argv.slice(2)
const check = args.includes("--check")
const pkgDir = args.find((a) => !a.startsWith("--"))
if (!pkgDir) {
  console.error("usage: gen-resource.mjs <package-dir> [--check]")
  process.exit(2)
}

const fail = (msg) => {
  console.error("gen-resource: " + msg)
  process.exit(1)
}

const outFile = join(pkgDir, "resources.generated.mbt")
const pkgPath = join(pkgDir, "moon.pkg")
if (!existsSync(pkgPath)) fail("missing " + pkgPath)
const pkgText = readFileSync(pkgPath, "utf8")
if (!/"opraying\/alchemy\/Alchemy"/.test(pkgText)) {
  fail(pkgDir + "/moon.pkg must import \"opraying/alchemy/Alchemy\"")
}
if (!/"opraying\/alchemy\/internal\/ffi"/.test(pkgText)) {
  fail(pkgDir + "/moon.pkg must import \"opraying/alchemy/internal/ffi\"")
}

const snake = (s) =>
  s
    .replace(/([A-Z]+)([A-Z][a-z])/g, "$1_$2")
    .replace(/([a-z0-9])([A-Z])/g, "$1_$2")
    .toLowerCase()

const resTagOf = (lines) => {
  for (const l of lines) {
    const m = /^\/\/\/\s*@resource(?:\(\s*"([^"]+)"\s*\)|\s+"([^"]+)")\s*$/.exec(l.trim())
    if (m) return m[1] ?? m[2]
  }
  return undefined
}
const keyOf = (line) => /^\/\/\/\s*@key\s+"([^"]+)"\s*$/.exec(line.trim())?.[1]

const files = readdirSync(pkgDir)
  .filter((f) => f.endsWith(".mbt") && !f.endsWith("_test.mbt") && !f.endsWith(".generated.mbt"))
  .sort()

const decls = []
for (const file of files) {
  const text = readFileSync(join(pkgDir, file), "utf8")
  for (const block of text.split(/^\/\/\/\|$/m)) {
    const lines = block.split("\n")
    const at = lines.findIndex((l) => /^(?:pub(?:\(all\))? |priv )?struct \w+/.test(l))
    if (at < 0) continue
    const resType = resTagOf(lines.slice(0, at))
    if (!resType) continue
    const head = /^(pub(?:\(all\))? |priv )?struct (\w+)(\[.*\])? \{$/.exec(lines[at])
    if (!head) fail(`${file}: cannot parse struct header "${lines[at]}"`)
    if (head[3]) fail(`${file}: ${head[2]} cannot be generic for @resource`)
    const end = lines.findIndex((l, i) => i > at && l === "}")
    if (end < 0) fail(`${file}: unterminated struct ${head[2]}`)
    const fields = []
    let key
    for (const raw of lines.slice(at + 1, end)) {
      const line = raw.trim()
      if (!line) continue
      const k = keyOf(line)
      if (k) {
        key = k
        continue
      }
      if (line.startsWith("//")) continue
      const fm = /^(?:priv )?(?:mut )?(\w+) : (.+?),?$/.exec(line)
      if (!fm) fail(`${file}: cannot parse field "${line}" in ${head[2]}`)
      fields.push({ name: fm[1], type: fm[2], key: key ?? fm[1] })
      key = undefined
    }
    decls.push({
      file,
      isPub: (head[1] ?? "").startsWith("pub"),
      structName: head[2],
      resType,
      fields,
    })
  }
}

if (decls.length === 0) fail(`no "/// @resource \\"...\\"" struct found in ${pkgDir}`)

function fieldToJsExpr(expr, type, where) {
  const t = type.trim()
  if (t === "String" || t === "Bool" || t === "Double" || t === "Int") {
    return `@ffi.js(${expr})`
  }
  if (t === "Json") return `@ffi.ffi_json_to_js(${expr})`
  if (t === "Array[String]") return `@ffi.ffi_str_array_to_js(${expr})`
  if (t === "Map[String, String]") return `@ffi.ffi_str_map_to_js(${expr})`
  fail(`${where}: unsupported @resource field type "${t}" (supported: String, Bool, Double, Int, Json, Array[String], Map[String, String], and T?)`)
}

function fieldToJsonExpr(expr, type) {
  const t = type.trim()
  if (t === "String") return `Json::string(${expr})`
  if (t === "Bool") return `Json::boolean(${expr})`
  if (t === "Double") return `Json::number(${expr})`
  if (t === "Int") return `Json::number(${expr}.to_double())`
  if (t === "Json") return expr
  if (t === "Array[String]") return `Json::array(${expr}.map(Json::string))`
  if (t === "Map[String, String]") {
    return `{ let _m : Map[String, Json] = Map([]); for k, v in ${expr} { _m[k] = Json::string(v) }; Json::object(_m) }`
  }
  return `Json::string("")`
}

const blocks = []
for (const d of decls) {
  const vis = d.isPub ? "pub " : ""
  const baseName = d.structName.endsWith("Props") ? d.structName.slice(0, -5) : d.structName
  const fnName = snake(baseName)
  const clsName = `${fnName}_class`

  blocks.push(
    `/// ResourceClass handle for \`${d.resType}\`.\n///\n/// - **Upstream**: \`alchemy/Resource.Resource\`\n${vis}fn ${clsName}() -> @Alchemy.ResourceClass[Json] {\n  @Alchemy.ResourceClass::make(${JSON.stringify(d.resType)})\n}`,
  )

  const jsonLines = [`let _m : Map[String, Json] = Map([])`]
  const jsLines = [`let _obj = @ffi.ffi_obj_new()`]
  for (const f of d.fields) {
    const cleanT = f.type.trim()
    const isOpt = cleanT.endsWith("?")
    const innerT = isOpt ? cleanT.slice(0, -1).trim() : cleanT
    const where = `${d.structName}.${f.name}`
    const jsExpr = fieldToJsExpr(isOpt ? "_v" : `props.${f.name}`, innerT, where)
    const jExpr = fieldToJsonExpr(isOpt ? "_v" : `self.${f.name}`, innerT)
    if (isOpt) {
      jsonLines.push(`match self.${f.name} {\n    Some(_v) => _m[${JSON.stringify(f.key)}] = ${jExpr}\n    None => ()\n  }`)
      jsLines.push(`match props.${f.name} {\n    Some(_v) => @ffi.ffi_obj_set(_obj, ${JSON.stringify(f.key)}, ${jsExpr})\n    None => ()\n  }`)
    } else {
      jsonLines.push(`_m[${JSON.stringify(f.key)}] = ${jExpr}`)
      jsLines.push(`@ffi.ffi_obj_set(_obj, ${JSON.stringify(f.key)}, ${jsExpr})`)
    }
  }
  jsonLines.push(`Json::object(_m)`)
  jsLines.push(`_obj`)

  blocks.push(
    `/// Encode \`${d.structName}\` as wire \`Json\`.\n///\n/// - **Extension**: Derived resource props JSON encoder in \`opraying/alchemy\`.\n${vis}fn ${d.structName}::to_json(self : ${d.structName}) -> Json {\n  ${jsonLines.join("\n  ")}\n}`,
  )

  blocks.push(
    `/// Declare a \`${d.resType}\` resource instance from typed \`${d.structName}\`.\n///\n/// - **Upstream**: \`alchemy/Resource.ResourceConstructor\`\n${vis}fn[R] ${fnName}(id : String, props : ${d.structName}) -> @Effect.Effect[@Alchemy.Resource[Json], @Effect.NoError, R] {\n  let _js : @ffi.Js = {\n    ${jsLines.join("\n    ")}\n  }\n  ${clsName}().create(id, _js)\n}`,
  )
}

function formatted(text) {
  const dir = mkdtempSync(join(tmpdir(), "gen-resource-"))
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
  "// Generated by scripts/gen-resource.mjs from the \"/// @resource\" structs of this package. Do not edit.\n\n" +
    blocks.map((b) => "///|\n" + b + "\n").join("\n"),
)

if (check) {
  const cur = existsSync(outFile) ? readFileSync(outFile, "utf8") : ""
  if (cur !== text) fail(`${outFile} is out of date (run without --check)`)
  console.log(`gen-resource: ${outFile} is up to date`)
} else {
  const cur = existsSync(outFile) ? readFileSync(outFile, "utf8") : undefined
  if (cur !== text) {
    writeFileSync(outFile, text)
    console.log(`gen-resource: ${outFile} (${decls.length} resource(s): ${decls.map((d) => d.structName).join(", ")})`)
  } else {
    console.log(`gen-resource: ${outFile} unchanged`)
  }
}
