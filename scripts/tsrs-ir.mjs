#!/usr/bin/env node
// Sharded TypeScript Semantic IR extractor powered by `tsrs` (`tsrs@7.1.0-beta.tsrs4`)
// for `alchemy` + all 37 `@alchemy.run/*` packages.
// Writes per-package/shard caches to `_build/tsrs-ir/<shard>.json` and merges
// into `_build/tsrs-ir.json`.
//
// Usage: node scripts/tsrs-ir.mjs [--refresh] [filter...]
import { createHash } from "node:crypto"
import { existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs"
import { tmpdir } from "node:os"
import { join, resolve } from "node:path"
import { fileURLToPath } from "node:url"
import { GENERATED_PACKAGE_SPECS, resolveSpecModules } from "./alchemy-manifest.mjs"

const IR_SCHEMA_VERSION = 1
const SHARD_DIR = "_build/tsrs-ir"
const MERGED_CACHE = "_build/tsrs-ir.json"

function sanitizeTypeStr(str) {
  if (!str) return ""
  return str.replace(/import\((["'])([^"']*?\/node_modules\/)([^"']+)\1\)/g, (_m, q, _prefix, rest) => {
    const spec = rest
      .replace(/^((?:@[^/]+\/)?[^/]+)\/(?:dist|lib|src)\//, "$1/")
      .replace(/(?:\.d)?\.[cm]?[jt]sx?$/, "")
      .replace(/\/index$/, "")
    return `import(${q}${spec}${q})`
  })
}

function formatDoc(raw) {
  if (!raw) return ""
  const text = typeof raw === "string" ? raw : Array.isArray(raw) ? raw.map((p) => p.text ?? "").join("") : ""
  return text.split("\n").map((l) => l.trim()).filter(Boolean)[0] ?? ""
}

function extractStringLiteral(chk, Sync, ty) {
  if (!ty) return undefined
  if (ty.isStringLiteral?.()) return ty.value
  const s = chk.typeToString(ty, undefined, Sync.TypeFormatFlags?.NoTruncation ?? 1)
  const m = /^"([^"]+)"$/.exec(s.trim())
  return m ? m[1] : undefined
}

function mapTsTypeToMbtKind(tStr) {
  const clean = tStr
    .replace(/\s*\|\s*undefined\b/g, "")
    .replace(/\bundefined\s*\|\s*/g, "")
    .trim()
  if (/^Input<(.+)>$/.test(clean)) return mapTsTypeToMbtKind(clean.replace(/^Input<(.+)>$/, "$1"))
  if (clean === "string" || /^("[^"]*"(\s*\|\s*"[^"]*")*)$/.test(clean)) return "String"
  if (clean === "boolean") return "Bool"
  if (clean === "number") return "Double"
  if (clean === "string[]" || clean === "readonly string[]" || clean === "Array<string>" || clean === "ReadonlyArray<string>") {
    return "Array[String]"
  }
  if (/^Record<string,\s*string>$/.test(clean)) return "Map[String, String]"
  return "Json"
}

function extractObjectFields(chk, Sync, ty, limit = 64) {
  if (!ty) return []
  const props = ty.getProperties?.() ?? []
  const fields = []
  for (const p of props) {
    if (fields.length >= limit) break
    const name = p.name
    if (!name || name.startsWith("__@") || name.startsWith("~")) continue
    const pt = chk.getTypeOfSymbol(p)
    const tStr = sanitizeTypeStr(chk.typeToString(pt, undefined, Sync.TypeFormatFlags?.NoTruncation ?? 1))
    const optional = Boolean(p.flags & Sync.SymbolFlags.Optional) || /\|\s*undefined\b/.test(tStr)
    const doc = formatDoc(p.getDocumentationComment?.(chk))
    fields.push({
      name,
      optional,
      typeStr: tStr,
      mbtKind: mapTsTypeToMbtKind(tStr),
      ...(doc ? { doc } : {}),
    })
  }
  return fields
}

function extractEffectSuccessType(chk, Sync, effTy) {
  if (!effTy) return undefined
  const varSym = effTy.getProperty?.("~effect/Effect")
  if (varSym) {
    const varTy = chk.getTypeOfSymbol(varSym)
    const aSym = varTy?.getProperty?.("_A")
    if (aSym) {
      const aTy = chk.getTypeOfSymbol(aSym)
      const sigs = chk.getSignaturesOfType(aTy, Sync.SignatureKind.Call) ?? []
      if (sigs[0]) return chk.getReturnTypeOfSignature(sigs[0])
    }
  }
  return undefined
}

function extractResourceInfo(chk, Sync, sym, ty) {
  const typeSym = ty.getProperty?.("Type")
  const propsSym = ty.getProperty?.("Props")
  if (!typeSym || !propsSym) return undefined
  const resourceType = extractStringLiteral(chk, Sync, chk.getTypeOfSymbol(typeSym))
  if (!resourceType) return undefined
  const propsTy = chk.getTypeOfSymbol(propsSym)
  const propsFields = extractObjectFields(chk, Sync, propsTy, 48)
  let attrFields = []
  try {
    let targetSym = sym
    if (sym.flags & Sync.SymbolFlags.Alias) {
      targetSym = chk.getAliasedSymbol(sym) ?? sym
    }
    const declTy = chk.getDeclaredTypeOfSymbol?.(targetSym)
    const declAttr = declTy?.getProperty?.("Attributes")
    if (declAttr) {
      attrFields = extractObjectFields(chk, Sync, chk.getTypeOfSymbol(declAttr), 24)
    }
  } catch {}
  if (attrFields.length === 0) {
    const sigs = chk.getSignaturesOfType(ty, Sync.SignatureKind.Call) ?? []
    for (const sig of sigs) {
      const retTy = chk.getReturnTypeOfSignature(sig)
      const rTy = extractEffectSuccessType(chk, Sync, retTy)
      const attrSym = rTy?.getProperty?.("Attributes")
      if (attrSym) {
        attrFields = extractObjectFields(chk, Sync, chk.getTypeOfSymbol(attrSym), 24)
        if (attrFields.length > 0) break
      }
    }
  }
  return { kind: "resource", resourceType, propsFields, attrFields }
}

function extractBindingInfo(chk, Sync, ty) {
  const keySym = ty.getProperty?.("key")
  const execSym = ty.getProperty?.("execute")
  if (!keySym || !execSym) return undefined
  const serviceId = extractStringLiteral(chk, Sync, chk.getTypeOfSymbol(keySym))
  if (!serviceId) return undefined
  const sigs = chk.getSignaturesOfType(ty, Sync.SignatureKind.Call) ?? []
  const arity = sigs[0]?.getParameters()?.length ?? 1
  return { kind: "binding", serviceId, arity }
}

function classifyExport(chk, Sync, sym, ty) {
  const tStr = sanitizeTypeStr(chk.typeToString(ty, undefined, Sync.TypeFormatFlags?.NoTruncation ?? 1))
  const propNames = new Set((ty.getProperties?.() ?? []).map((p) => p.name))

  const res = extractResourceInfo(chk, Sync, sym, ty)
  if (res) return { ...res, tsType: tStr }

  const bind = extractBindingInfo(chk, Sync, ty)
  if (bind) return { ...bind, tsType: tStr }

  if (propNames.has("~effect/Layer") || /^Layer<|^Layer\./.test(tStr)) {
    return { kind: "layer_const", tsType: tStr }
  }
  if (propNames.has("~effect/Context/Service") && !propNames.has("key")) {
    const ident = extractStringLiteral(chk, Sync, ty.getProperty("key") ? chk.getTypeOfSymbol(ty.getProperty("key")) : undefined)
    return { kind: "service_tag", identifier: ident, tsType: tStr }
  }
  if (propNames.has("~effect/Context/Reference")) {
    return { kind: "reference", tsType: tStr }
  }
  if (propNames.has("~effect/Config")) {
    return { kind: "config", tsType: tStr }
  }

  const sigs = chk.getSignaturesOfType(ty, Sync.SignatureKind.Call) ?? []
  if (sigs.length > 0) {
    const sig = sigs[0]
    const params = sig.getParameters().map((p) => {
      const pt = chk.getTypeOfSymbol(p)
      const ptStr = sanitizeTypeStr(chk.typeToString(pt, undefined, Sync.TypeFormatFlags?.NoTruncation ?? 1))
      const optional = Boolean(p.flags & Sync.SymbolFlags.Optional) || /\|\s*undefined\b/.test(ptStr)
      return { name: p.name, optional, typeStr: ptStr, mbtKind: mapTsTypeToMbtKind(ptStr) }
    })
    const retTy = chk.getReturnTypeOfSignature(sig)
    const retStr = sanitizeTypeStr(chk.typeToString(retTy, undefined, Sync.TypeFormatFlags?.NoTruncation ?? 1))
    const retProps = new Set((retTy.getProperties?.() ?? []).map((p) => p.name))
    let retKind = "value"
    if (retProps.has("~effect/Layer") || /^Layer<|^Layer\./.test(retStr)) retKind = "layer"
    else if (retProps.has("~effect/Effect") || /^Effect<|^Effect\./.test(retStr)) retKind = "effect"
    else if (/^Promise</.test(retStr)) retKind = "promise"
    return {
      kind: retKind === "layer" ? "layer_fn" : "fn",
      params,
      returnType: retStr,
      retKind,
      tsType: tStr,
    }
  }

  const csigs = chk.getSignaturesOfType(ty, Sync.SignatureKind.Construct) ?? []
  if (csigs.length > 0 || tStr.includes("YieldableError") || tStr.includes("TaggedError")) {
    return { kind: "class_or_error", tsType: tStr }
  }
  return { kind: "value", tsType: tStr }
}

function fingerprintShard(spec, modules, repoRoot) {
  const h = createHash("sha256")
  h.update(String(IR_SCHEMA_VERSION))
  h.update(spec.mbtPkg + "::" + spec.npmPkg + "::" + spec.shard)
  const pjPath = join(repoRoot, "node_modules", spec.npmPkg, "package.json")
  if (existsSync(pjPath)) h.update(readFileSync(pjPath, "utf8"))
  for (const m of modules) h.update(m.importSpec + ":" + m.dtsPath)
  h.update(readFileSync(fileURLToPath(import.meta.url), "utf8"))
  return h.digest("hex")
}

async function extractShard(spec, Sync, api, repoRoot, refresh) {
  const modules = resolveSpecModules(spec, repoRoot)
  mkdirSync(join(repoRoot, SHARD_DIR), { recursive: true })
  const shardFile = join(repoRoot, SHARD_DIR, `${spec.shard}.json`)
  const fp = fingerprintShard(spec, modules, repoRoot)
  if (!refresh && existsSync(shardFile)) {
    try {
      const cached = JSON.parse(readFileSync(shardFile, "utf8"))
      if (cached.fingerprint === fp) return cached
    } catch {}
  }

  if (modules.length === 0) {
    const empty = { schemaVersion: IR_SCHEMA_VERSION, fingerprint: fp, mbtPkg: spec.mbtPkg, npmPkg: spec.npmPkg, modules: [] }
    writeFileSync(shardFile, JSON.stringify(empty, null, 2))
    return empty
  }

  const work = mkdtempSync(join(tmpdir(), `tsrs-${spec.shard}-`))
  const outModules = []
  try {
    const tc = join(work, "tsconfig.json")
    writeFileSync(
      tc,
      JSON.stringify({
        compilerOptions: { noEmit: true, skipLibCheck: true, types: [] },
        files: modules.map((m) => resolve(repoRoot, m.dtsPath)),
      }),
    )
    const snap = api.createSnapshot({ openProjects: [tc] })
    const proj = snap.getConfiguredProject(tc)
    const chk = proj.checker

    for (const mod of modules) {
      const absDts = resolve(repoRoot, mod.dtsPath)
      const sf = proj.program.getSourceFile(absDts)
      if (!sf) continue
      const modSym = chk.getSymbolAtLocation(sf)
      const expSyms = modSym ? chk.getExportsOfModule(modSym) : []
      const decls = []

      for (const s of expSyms) {
        const name = s.name
        if (name === "default" || name.startsWith("_")) continue
        let targetSym = s
        if (s.flags & Sync.SymbolFlags.Alias) {
          try {
            targetSym = chk.getAliasedSymbol(s) ?? s
          } catch {}
        }
        const isPureTypeOnly =
          !(s.flags & Sync.SymbolFlags.Value) &&
          !(targetSym.flags & Sync.SymbolFlags.Value)
        if (isPureTypeOnly) continue

        const ty = chk.getTypeOfSymbol(s)
        const doc = formatDoc(s.getDocumentationComment?.(chk))
        const info = classifyExport(chk, Sync, s, ty)
        decls.push({ name, ...(doc ? { doc } : {}), ...info })
      }

      decls.sort((a, b) => a.name.localeCompare(b.name))
      outModules.push({
        subpath: mod.subpath,
        importSpec: mod.importSpec,
        decls,
      })
    }
  } finally {
    rmSync(work, { recursive: true, force: true })
  }

  const shardData = {
    schemaVersion: IR_SCHEMA_VERSION,
    fingerprint: fp,
    mbtPkg: spec.mbtPkg,
    npmPkg: spec.npmPkg,
    prefix: spec.prefix,
    modules: outModules,
  }
  writeFileSync(shardFile, JSON.stringify(shardData, null, 2))
  return shardData
}

export async function loadAlchemyIR(opts = {}) {
  const repoRoot = resolve(opts.repoRoot ?? process.cwd())
  const refresh = Boolean(opts.refresh)
  const filters = opts.filters ?? []
  const specs =
    filters.length > 0
      ? GENERATED_PACKAGE_SPECS.filter((s) =>
          filters.some((f) => s.mbtPkg.toLowerCase().includes(f.toLowerCase()) || s.npmPkg.toLowerCase().includes(f.toLowerCase())),
        )
      : GENERATED_PACKAGE_SPECS

  const Sync = await import("tsrs/sync")
  const tsrsBin = join(repoRoot, "node_modules/.bin/tsrs")
  const api = new Sync.API({ cwd: repoRoot, tsserverPath: tsrsBin })

  const packages = {}
  for (const spec of specs) {
    const t0 = Date.now()
    const shard = await extractShard(spec, Sync, api, repoRoot, refresh)
    packages[spec.mbtPkg] = shard
    const totalDecls = shard.modules.reduce((acc, m) => acc + m.decls.length, 0)
    console.log(`tsrs-ir: ${spec.mbtPkg} (${spec.npmPkg}): ${shard.modules.length} module(s), ${totalDecls} decl(s) [${Date.now() - t0}ms]`)
  }

  if (filters.length === 0) {
    mkdirSync(join(repoRoot, "_build"), { recursive: true })
    writeFileSync(join(repoRoot, MERGED_CACHE), JSON.stringify({ schemaVersion: IR_SCHEMA_VERSION, packages }, null, 2))
  }
  return { schemaVersion: IR_SCHEMA_VERSION, packages }
}

if (import.meta.url === `file://${process.argv[1]}`) {
  const argv = process.argv.slice(2)
  const refresh = argv.includes("--refresh")
  const filters = argv.filter((a) => !a.startsWith("--"))
  await loadAlchemyIR({ refresh, filters })
}
