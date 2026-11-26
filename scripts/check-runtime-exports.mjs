#!/usr/bin/env node
// Runtime export audit for generated provider packages.
// For every `ffi_mod_N` loader and every lazy call site in `*.generated.mbt`, dynamically
// import the upstream ESM module and verify the export exists with the shape the call expects:
//   ffi_lazy_resource_create / _ref  -> function (ResourceClass) with a callable .ref for _ref
//   ffi_lazy_binding_call            -> function
//   ffi_lazy_fn_call                 -> function
//   ffi_lazy_layer_call_promise      -> function
//   ffi_lazy_layer_const_promise     -> non-function value (Layer constant)
//   ffi_lazy_const_get               -> any defined value
// Import failures caused by the host rather than the binding (an optional peer package such as
// `vite`/`astro` not installed, a Bun/Workers-only `.ts` source or `cloudflare:` import) are
// reported as "host" skips and only fail the run under --strict.
// Usage: node scripts/check-runtime-exports.mjs [Pkg ...] [--json] [--strict]
import { readdirSync, readFileSync, statSync } from "node:fs"
import { join, dirname } from "node:path"
import { fileURLToPath } from "node:url"

const root = join(dirname(fileURLToPath(import.meta.url)), "..")
const args = process.argv.slice(2)
const asJson = args.includes("--json")
const strict = args.includes("--strict")
const HOST_IMPORT_FAILURE = [
  /Cannot find package '[^']+'/,
  /Stripping types is currently unsupported/,
  /Cannot find module '[^']+\.ts'/,
  /Received protocol '[a-z]+:'/,
]
const only = new Set(args.filter((a) => !a.startsWith("--")))

const pkgs = readdirSync(root).filter((d) => {
  if (only.size && !only.has(d)) return false
  try { return statSync(join(root, d, "ffi.generated.mbt")).isFile() } catch { return false }
})

const loaderRe = /extern "js" fn (ffi_mod_\d+)\(\)[^=]*=\s*#\|\s*\(\) => \(\) => import\("([^"]+)"\)/g
const callRe = /@ffi\.(ffi_lazy_[a-z_]+)\((ffi_mod_\d+)\(\), "([^"]+)"/g

const sites = []
for (const pkg of pkgs) {
  const dir = join(root, pkg)
  const loaders = new Map()
  for (const m of readFileSync(join(dir, "ffi.generated.mbt"), "utf8").matchAll(loaderRe)) loaders.set(m[1], m[2])
  for (const f of readdirSync(dir).filter((f) => f.endsWith(".generated.mbt"))) {
    const text = readFileSync(join(dir, f), "utf8")
    for (const m of text.matchAll(callRe)) {
      const spec = loaders.get(m[2])
      sites.push({ pkg, file: f, kind: m[1], spec, name: m[3] })
    }
  }
}

const modCache = new Map()
const load = (spec) => {
  if (!modCache.has(spec)) modCache.set(spec, import(spec).then((m) => ({ m }), (e) => ({ e })))
  return modCache.get(spec)
}

const problems = []
const hostSkips = []
const seen = new Set()
for (const s of sites) {
  const key = s.kind + "|" + s.spec + "|" + s.name
  if (seen.has(key)) continue
  seen.add(key)
  if (!s.spec) { problems.push({ ...s, issue: "loader not found" }); continue }
  const r = await load(s.spec)
  if (r.e) {
    const msg = String(r.e?.message ?? r.e).split("\n")[0]
    const host = HOST_IMPORT_FAILURE.some((re) => re.test(msg))
    ;(host && !strict ? hostSkips : problems).push({ ...s, issue: "import failed: " + msg })
    continue
  }
  const v = r.m[s.name]
  const t = typeof v
  let issue = null
  switch (s.kind) {
    case "ffi_lazy_resource_create":
      if (t !== "function") issue = "expected ResourceClass function, got " + t
      break
    case "ffi_lazy_resource_ref":
      if (t !== "function") issue = "expected ResourceClass function, got " + t
      else if (typeof v.ref !== "function") issue = "ResourceClass has no callable .ref"
      break
    case "ffi_lazy_binding_call":
    case "ffi_lazy_fn_call":
    case "ffi_lazy_layer_call_promise":
      if (t !== "function") issue = "expected function, got " + t
      break
    case "ffi_lazy_layer_const_promise":
      if (v === undefined) issue = "export is undefined"
      else if (t === "function") issue = "expected Layer constant, got function (would need a call)"
      break
    case "ffi_lazy_const_get":
      if (v === undefined) issue = "export is undefined"
      break
  }
  if (issue) problems.push({ ...s, issue })
}

if (asJson) {
  console.log(JSON.stringify({ sites: seen.size, problems, hostSkips }, null, 2))
} else {
  const byIssue = new Map()
  for (const p of problems) {
    const k = p.issue.replace(/:.*/, "")
    byIssue.set(k, (byIssue.get(k) ?? 0) + 1)
  }
  for (const p of problems.slice(0, 60)) console.log(`${p.pkg}/${p.file}: ${p.kind} ${p.spec}#${p.name}: ${p.issue}`)
  if (problems.length > 60) console.log(`... ${problems.length - 60} more`)
  const hostCauses = new Map()
  for (const h of hostSkips) {
    const k = (h.issue.match(/Cannot find package '[^']+'|Stripping types|\.ts'|protocol '[a-z]+:'/) ?? ["other"])[0]
    hostCauses.set(k, (hostCauses.get(k) ?? 0) + 1)
  }
  if (hostSkips.length) console.log(`host-skipped ${hostSkips.length} call site(s) (optional peers / Bun- or Workers-only modules): ${JSON.stringify(Object.fromEntries(hostCauses))}`)
  console.log(`check-runtime-exports: ${pkgs.length} package(s), ${seen.size} unique call site(s), ${problems.length} problem(s)` + (byIssue.size ? " " + JSON.stringify(Object.fromEntries(byIssue)) : ""))
}
process.exit(problems.length ? 1 : 0)