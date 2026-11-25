#!/usr/bin/env node
// Static ABI linter for MoonBit v0.10.22 `--target js` `extern "js"` signatures.
// Usage: node scripts/check-extern-abi.mjs [--report] [--json] [path ...]
import { readdirSync, readFileSync, statSync } from "node:fs"
import { join, relative, resolve, sep } from "node:path"
import { classifyExternType, splitTopLevel } from "./abi.mjs"

const SKIP_DIRS = new Set(["_build", "node_modules", ".git", ".mooncakes", "_release"])

const CANONICAL_INT64_NORMALIZERS = new Set(["internal/ffi/ffi.mbt::ffi_i64_out"])
const CANONICAL_UINT64_NORMALIZERS = new Set([])
const UINT64_RETURN_ALLOWLIST = new Set([])
const CANONICAL_UINT_NORMALIZERS = new Set(["internal/ffi/ffi.mbt::ffi_u32_out"])
const BOUNDED_INT_RETURN_ALLOWLIST = new Set([
  "internal/ffi/ffi.mbt::ffi_to_int32",
  "internal/ffi/ffi.mbt::ffi_to_u32",
])

const argv = process.argv.slice(2)
const reportOnly = argv.includes("--report")
const jsonOutput = argv.includes("--json")
const targets = argv.filter((a) => !a.startsWith("--"))
const repoRoot = process.cwd()

function toPosix(p) {
  return p.split(sep).join("/")
}

function collectMbtFiles(rootPath, acc = []) {
  const st = statSync(rootPath)
  if (st.isFile()) {
    if (rootPath.endsWith(".mbt") && !rootPath.endsWith("_test.mbt")) acc.push(rootPath)
    return acc
  }
  for (const ent of readdirSync(rootPath, { withFileTypes: true })) {
    if (SKIP_DIRS.has(ent.name)) continue
    const full = join(rootPath, ent.name)
    if (ent.isDirectory()) collectMbtFiles(full, acc)
    else if (ent.name.endsWith(".mbt") && !ent.name.endsWith("_test.mbt")) acc.push(full)
  }
  return acc
}

function stripCommentsPreservingLines(src) {
  return src
    .split("\n")
    .map((line) => {
      if (/^\s*#\|/.test(line)) return " ".repeat(line.length)
      let inStr = false
      let esc = false
      for (let i = 0; i < line.length; i++) {
        const ch = line[i]
        if (inStr) {
          if (esc) esc = false
          else if (ch === "\\") esc = true
          else if (ch === "\"") inStr = false
        } else {
          if (ch === "\"") inStr = true
          else if (ch === "/" && line[i + 1] === "/") return line.slice(0, i) + " ".repeat(line.length - i)
        }
      }
      return line
    })
    .join("\n")
}

function countExternJsOccurrences(cleaned) {
  let count = 0
  let inStr = false
  let esc = false
  for (let i = 0; i < cleaned.length; i++) {
    const ch = cleaned[i]
    if (inStr) {
      if (esc) esc = false
      else if (ch === "\\") esc = true
      else if (ch === "\"") inStr = false
      continue
    }
    if (ch === "\"") {
      inStr = true
      continue
    }
    if (ch === "e" && (i === 0 || !/[A-Za-z0-9_]/.test(cleaned[i - 1])) && cleaned.startsWith("extern", i)) {
      const m = /^extern[ \t]+"js"/.exec(cleaned.slice(i))
      if (m) {
        count++
        i += m[0].length - 1
      }
    }
  }
  return count
}

function collectExternalTypes(allRepoFiles) {
  const externalTypes = new Set(["Js", "@ffi.Js"])
  for (const f of allRepoFiles) {
    const src = readFileSync(f, "utf8")
    const rel = toPosix(relative(repoRoot, f))
    const pkgDir = rel.includes("/") ? rel.slice(0, rel.lastIndexOf("/")) : ""
    const pkgShort = pkgDir.includes("/") ? pkgDir.slice(pkgDir.lastIndexOf("/") + 1) : pkgDir
    const re = /#external\b[^\n]*\n(?:\s*#[^\n]*\n|\s*\/\/[^\n]*\n)*\s*(?:pub(?:\([^)]*\))?\s+)?type\s+([A-Z][A-Za-z0-9_]*)/g
    let m
    while ((m = re.exec(src))) {
      const name = m[1]
      externalTypes.add(name)
      if (pkgShort) externalTypes.add(`@${pkgShort}.${name}`)
    }
  }
  return externalTypes
}

function lineNumberAt(src, index) {
  let line = 1
  for (let i = 0; i < index; i++) {
    if (src.charCodeAt(i) === 10) line++
  }
  return line
}

function parseExternDecls(src) {
  const cleaned = stripCommentsPreservingLines(src)
  const externTextCount = countExternJsOccurrences(cleaned)
  const decls = []
  const re =
    /(?:^|\n)[ \t]*(?:pub(?:\([^)]*\))?\s+)?extern[ \t]+"js"[ \t]+fn(?:\s*(\[[^\]]*\]))?\s+([A-Za-z0-9_]+)(?:\s*(\[[^\]]*\]))?\s*\(/g
  let m
  while ((m = re.exec(cleaned))) {
    const tparams = (m[1] || m[3] || "").trim()
    const fnName = m[2]
    const declLine = lineNumberAt(cleaned, m.index + (m[0].startsWith("\n") ? 1 : 0))
    let i = m.index + m[0].length
    let depth = 1
    const paramsStart = i
    while (i < cleaned.length && depth > 0) {
      const ch = cleaned[i]
      if (ch === "(") depth++
      else if (ch === ")") depth--
      i++
    }
    if (depth !== 0) continue
    const paramsRaw = cleaned.slice(paramsStart, i - 1)
    const afterParams = i
    let eqIdx = -1
    let d = 0
    for (let j = afterParams; j < cleaned.length; j++) {
      const ch = cleaned[j]
      if (ch === "(" || ch === "[" || ch === "{") d++
      else if (ch === ")" || ch === "]" || ch === "}") d--
      else if (d === 0 && ch === "=") {
        eqIdx = j
        break
      }
    }
    if (eqIdx < 0) continue
    const retClause = cleaned.slice(afterParams, eqIdx).trim()
    const retType = retClause.startsWith("->") ? retClause.slice(2).trim() : ""
    const params = []
    for (const part of splitTopLevel(paramsRaw, ",")) {
      const trimmed = part.trim()
      if (!trimmed) continue
      const colonIdx = trimmed.indexOf(":")
      if (colonIdx < 0) continue
      params.push({
        name: trimmed.slice(0, colonIdx).trim(),
        type: trimmed.slice(colonIdx + 1).replace(/\s+/g, " ").trim(),
      })
    }
    decls.push({ fnName, tparams, line: declLine, params, retType: retType.replace(/\s+/g, " ").trim() })
  }
  return { decls, externTextCount }
}

const allRepoFiles = collectMbtFiles(repoRoot)
const externalTypes = collectExternalTypes(allRepoFiles)
const scanFiles = targets.length > 0 ? targets.flatMap((t) => collectMbtFiles(resolve(repoRoot, t))) : allRepoFiles
scanFiles.sort()

let totalExterns = 0
let totalExternTextOccurrences = 0
const violations = []

for (const file of scanFiles) {
  const rel = toPosix(relative(repoRoot, file))
  const src = readFileSync(file, "utf8")
  const { decls, externTextCount } = parseExternDecls(src)
  totalExternTextOccurrences += externTextCount
  if (externTextCount !== decls.length) {
    violations.push({
      file: rel,
      line: 1,
      fn: "<parser>",
      slot: "file",
      type: `extern "js" count=${externTextCount}, parsed=${decls.length}`,
      code: "unparsed_extern_decl",
      reason: `Found ${externTextCount} extern "js" occurrences but parsed ${decls.length}.`,
    })
  }
  for (const decl of decls) {
    totalExterns++
    const key = `${rel}::${decl.fnName}`
    const opts = {
      externalTypes,
      allowRawInt64Param: CANONICAL_INT64_NORMALIZERS.has(key),
      allowRawUInt64Param: CANONICAL_UINT64_NORMALIZERS.has(key),
      allowRawUInt64Return: UINT64_RETURN_ALLOWLIST.has(key),
      allowRawUIntParam: CANONICAL_UINT_NORMALIZERS.has(key),
      allowRawInt32Return: BOUNDED_INT_RETURN_ALLOWLIST.has(key),
      strictExternalOption: true,
    }
    if (decl.tparams) {
      violations.push({
        file: rel,
        line: decl.line,
        fn: decl.fnName,
        slot: "type_params",
        type: decl.tparams,
        code: "generic_extern",
        reason: `Generic extern "js" declaration is forbidden.`,
      })
    }
    for (const p of decl.params) {
      const check = classifyExternType(p.type, { ...opts, position: "param" })
      if (!check.allowed) {
        violations.push({ file: rel, line: decl.line, fn: decl.fnName, slot: `param ${p.name}`, type: p.type, code: check.code, reason: check.reason })
      }
    }
    if (decl.retType) {
      const check = classifyExternType(decl.retType, { ...opts, position: "return" })
      if (!check.allowed) {
        violations.push({ file: rel, line: decl.line, fn: decl.fnName, slot: "return", type: decl.retType, code: check.code, reason: check.reason })
      }
    }
  }
}

if (jsonOutput) {
  console.log(JSON.stringify({ filesScanned: scanFiles.length, externsScanned: totalExterns, externTextOccurrences: totalExternTextOccurrences, violationCount: violations.length, violations }, null, 2))
} else {
  console.log(`check-extern-abi: scanned ${scanFiles.length} file(s), ${totalExterns} extern "js" fn(s) (text=${totalExternTextOccurrences}), ${violations.length} violation(s)`)
  for (const v of violations) {
    console.log(`  ${v.file}:${v.line} ${v.fn} [${v.slot}: ${v.type}] (${v.code}) — ${v.reason}`)
  }
}

if (!reportOnly && violations.length > 0) process.exit(1)
