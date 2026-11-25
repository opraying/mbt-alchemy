#!/usr/bin/env node
// Idempotent provenance checker & stamper for hand-written public functions across core packages.
// Usage: node scripts/stamp-handwritten-docs.mjs [--check] [--pkg Name]
import { existsSync, readdirSync, readFileSync, writeFileSync } from "node:fs"
import { join } from "node:path"
import { HANDWRITTEN_PACKAGES } from "./alchemy-manifest.mjs"

const argv = process.argv.slice(2)
const checkMode = argv.includes("--check")
const pkgIdx = argv.indexOf("--pkg")
const onlyPkg = pkgIdx >= 0 ? argv[pkgIdx + 1] : undefined

const targetPkgs = HANDWRITTEN_PACKAGES.filter((p) => p !== "internal/ffi" && (!onlyPkg || p === onlyPkg))
let unstamped = 0
let filesUpdated = 0

for (const pkgName of targetPkgs) {
  if (!existsSync(pkgName)) continue
  for (const f of readdirSync(pkgName).sort()) {
    if (!f.endsWith(".mbt") || f.endsWith("_test.mbt") || f.endsWith(".generated.mbt")) continue
    const filePath = join(pkgName, f)
    const lines = readFileSync(filePath, "utf8").split("\n")
    const edits = []
    for (let i = 0; i < lines.length; i++) {
      const m = /^pub\s+(?:async\s+)?fn(?:\[[^\]]*\])?\s+(?:(\w+)::)?(\w+)\s*\(/.exec(lines[i])
      if (!m) continue
      let attrTop = i
      while (attrTop > 0 && /^#\S/.test(lines[attrTop - 1])) attrTop--
      let docTop = attrTop
      while (docTop > 0 && /^\/\/\/(?:$|\s|[^|])/.test(lines[docTop - 1])) {
        if (lines[docTop - 1].startsWith("///|")) break
        docTop--
      }
      const existingDoc = lines.slice(docTop, attrTop).join("\n")
      if (/\*\*(?:Upstream|Extension)\*\*:/.test(existingDoc)) continue
      unstamped++
      if (!checkMode) {
        const hasDoc = docTop < attrTop
        const insert = hasDoc
          ? ["///", `/// - **Extension**: MoonBit idiomatic API helper in \`opraying/alchemy/${pkgName}\`.`]
          : [`/// - **Extension**: MoonBit idiomatic API helper in \`opraying/alchemy/${pkgName}\`.`]
        edits.push({ at: attrTop, lines: insert })
      } else {
        console.error(`stamp-handwritten-docs: ${filePath}:${i + 1} missing Upstream/Extension doc`)
      }
    }
    if (edits.length > 0 && !checkMode) {
      const next = [...lines]
      for (let i = edits.length - 1; i >= 0; i--) next.splice(edits[i].at, 0, ...edits[i].lines)
      writeFileSync(filePath, next.join("\n"))
      filesUpdated++
    }
  }
}

if (checkMode) {
  if (unstamped > 0) process.exit(1)
  console.log("stamp-handwritten-docs: all hand-written public fns carry Upstream/Extension records")
} else {
  console.log(`stamp-handwritten-docs: stamped ${unstamped} fn(s) across ${filesUpdated} file(s)`)
}
