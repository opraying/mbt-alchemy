// Environment (requirement) model for gen-alchemy: maps the Effect channels the IR records
// (`layerIn` / `layerOut` / `effectReq` / resource `providers`) onto MoonBit capability traits.
//
// - Core stack services (`Stack`, `Stage`, `HttpClient`, `FileSystem`, …) map onto the
//   hand-written traits of `opraying/alchemy/Alchemy` and `opraying/effect/*`; `@Alchemy.StackServices`
//   / `@Alchemy.StackEnv[P]` implement them (Alchemy/env.mbt).
// - Every other service is owned by a provider family (`@alchemy.run/<x>` npm package): the
//   family root package (`Cloudflare`, `Aws`, `Gcp`, `Docker`, …) declares a phantom service
//   type, a `Has<Name>` trait, and forwarding impls for `StackEnv[P]` / `With[A, R]`.
// - A `ProviderCollection` (`Cloudflare.Providers`) is a family capability too; resource
//   constructors require it (upstream `ResourceClass<R>` requires `R["Providers"]`).
// - Resources without a collection require their own `Provider<R>` (`Has<Handle>Provider`).
// - A member the model cannot name (type parameters, generic services) makes the whole
//   environment untracked: the binding stays generic and documents why.

export const CORE_CAPS = {
  Stack: { trait: "@Alchemy.HasStack", svc: "@Alchemy.StackSpec" },
  Stage: { trait: "@Alchemy.HasStage", svc: "@Alchemy.Stage" },
  Scope: { trait: "@Effect.HasScope", svc: "@Effect.Scope" },
  FileSystem: { trait: "@FileSystem.HasFileSystem", svc: "@FileSystem.FileSystem", imp: "opraying/effect/FileSystem" },
  Digest: { trait: "@Crypto.HasDigest", svc: "@Crypto.Digest", imp: "opraying/effect/Crypto" },
  SecureRandom: { trait: "@Crypto.HasSecureRandom", svc: "@Crypto.SecureRandom", imp: "opraying/effect/Crypto" },
  Path: { trait: "@Path.HasPath", svc: "@Path.Path", imp: "opraying/effect/Path" },
  AlchemyContext: { trait: "@Alchemy.HasAlchemyContext", svc: "@Alchemy.AlchemyContext" },
  HttpClient: { trait: "@Http.HasHttpClient", svc: "@Http.HttpClient", imp: "opraying/effect/Http" },
  ChildProcessSpawner: { trait: "@Process.HasChildProcessSpawner", svc: "@Process.ChildProcessSpawner", imp: "opraying/effect/Process" },
  AuthProviders: { trait: "@Auth.HasAuthProviders", svc: "@Auth.AuthProviders", imp: "opraying/alchemy/Auth" },
  ProfileStore: { trait: "@Auth.HasProfileStore", svc: "@Auth.ProfileStore", imp: "opraying/alchemy/Auth" },
  CredentialsStore: { trait: "@Auth.HasCredentialsStore", svc: "@Auth.CredentialsStore", imp: "opraying/alchemy/Auth" },
  Interaction: { trait: "@Alchemy.HasInteraction", svc: "@Alchemy.Interaction" },
  ArtifactStore: { trait: "@Alchemy.HasArtifacts", svc: "@Alchemy.Artifacts" },
  Artifacts: { trait: "@Alchemy.HasArtifacts", svc: "@Alchemy.Artifacts" },
  ResourceContext: { trait: "@Alchemy.HasResourceContext", svc: "@Alchemy.ResourceContext" },
}
for (const c of Object.values(CORE_CAPS)) c.method = snakeCase(c.trait.split(".").pop().slice(3)) + "_cap"

const CORE_ORIGINS = new Set(["alchemy", "effect"])

export function snakeCase(s) {
  return String(s ?? "")
    .replace(/([A-Z]+)([A-Z][a-z])/g, "$1_$2")
    .replace(/([a-z0-9])([A-Z])/g, "$1_$2")
    .replace(/[^A-Za-z0-9_]/g, "_")
    .replace(/_+/g, "_")
    .replace(/^_|_$/g, "")
    .toLowerCase()
}

function pascalCase(s) {
  return String(s ?? "")
    .split(/[^A-Za-z0-9]+/)
    .filter(Boolean)
    .map((w) => w[0].toUpperCase() + w.slice(1))
    .join("")
}

function alloc(used, preferred, suffix) {
  if (!used.has(preferred)) {
    used.add(preferred)
    return preferred
  }
  let i = 2
  let cand = preferred + suffix
  while (used.has(cand)) cand = preferred + suffix + i++
  used.add(cand)
  return cand
}

// specs: GENERATED_PACKAGE_SPECS; ir: merged IR; handles: { [resourceType]: { pkg, handle } };
// usedTypesByPkg: { [pkg]: Set } (overlay + handle types, mutated with capability names).
export function buildEnvModel(specs, ir, handles, usedTypesByPkg) {
  const familyRoot = {}
  const familyOf = {}
  for (const s of specs) {
    familyOf[s.mbtPkg] = s.npmPkg
    if (!familyRoot[s.npmPkg]) familyRoot[s.npmPkg] = s.mbtPkg
  }
  const families = new Set(Object.keys(familyRoot))
  const decls = []
  for (const s of specs) {
    for (const m of ir.packages[s.mbtPkg]?.modules ?? []) for (const d of m.decls) decls.push({ pkg: s.mbtPkg, d })
  }

  // Collections: owner family = the family whose layers output the collection (prefer the npm
  // name matching the key), else the first family whose resources require it.
  const colOwner = {}
  const colName = {}
  const colCandidates = {}
  for (const { pkg, d } of decls) {
    for (const m of d.layerOut ?? []) {
      if (m.kind !== "collection") continue
      colName[m.key] = m.name
      ;(colCandidates[m.key] ??= new Set()).add(familyOf[pkg])
    }
  }
  for (const { pkg, d } of decls) {
    if (d.kind === "resource" && d.providers?.kind === "collection") {
      colName[d.providers.key] ??= d.providers.name
      if (!colCandidates[d.providers.key]) (colCandidates[d.providers.key] = new Set()).add(familyOf[pkg])
    }
  }
  for (const [key, fams] of Object.entries(colCandidates)) {
    const list = [...fams]
    const match = list.find((f) => f.toLowerCase().replace(/^@alchemy\.run\//, "").replace(/-/g, "") === key.toLowerCase())
    colOwner[key] = match ?? list[0]
  }

  // Self-provider resources: resourceType -> { pkg, handle, trait, method }.
  const selfProv = {}
  for (const { pkg, d } of decls) {
    if (d.kind !== "resource" || d.providers?.kind === "collection") continue
    const h = handles[d.resourceType]
    if (!h || h.pkg !== pkg || selfProv[d.resourceType]) continue
    const used = usedTypesByPkg[pkg]
    selfProv[d.resourceType] = {
      pkg,
      handle: h.handle,
      trait: alloc(used, `Has${h.handle}Provider`, "Cap"),
      method: `${snakeCase(h.handle)}_provider_cap`,
    }
  }

  // Family services: key "<origin>|<name>" per owner family.
  const famSvc = {} // fam -> Map(key -> { name, origin })
  const owner = (m, usingFam) => {
    if (m.kind !== "service") return undefined
    if (!m.origin || CORE_ORIGINS.has(m.origin)) return CORE_CAPS[m.name] ? "core" : undefined
    return families.has(m.origin) ? m.origin : usingFam
  }
  for (const { pkg, d } of decls) {
    for (const m of [...(d.layerIn ?? []), ...(d.layerOut ?? []), ...(d.effectReq ?? [])]) {
      const o = owner(m, familyOf[pkg])
      if (!o || o === "core") continue
      const key = `${m.origin}|${m.name}`
      ;(famSvc[o] ??= new Map()).set(key, { name: m.name, origin: m.origin })
    }
  }

  // Allocate names in each family root.
  const svcCaps = {} // fam -> { key -> cap }
  const colCaps = {} // key -> cap
  for (const fam of families) {
    const root = familyRoot[fam]
    const used = usedTypesByPkg[root]
    for (const [key, col] of Object.entries(colOwner)) {
      if (col !== fam) continue
      colCaps[key] = {
        pkg: root,
        key,
        type: alloc(used, colName[key] ?? "Providers", "Collection"),
        trait: alloc(used, `Has${colName[key] ?? "Providers"}`, "Cap"),
        method: `${key.toLowerCase().replace(/[^a-z0-9]+/g, "_")}_providers_cap`,
      }
    }
    const caps = (svcCaps[fam] = {})
    const byName = {}
    for (const [key, s] of [...(famSvc[fam] ?? new Map()).entries()].sort((a, b) => a[0].localeCompare(b[0]))) {
      const base = pascalCase(s.name)
      const n = (byName[base] = (byName[base] ?? 0) + 1)
      const stem = n === 1 ? base : base + pascalCase(String(s.origin).split("/").pop())
      caps[key] = {
        pkg: root,
        name: s.name,
        origin: s.origin,
        type: alloc(used, stem.endsWith("Service") ? stem : `${stem}Service`, "Cap"),
        trait: alloc(used, `Has${stem}`, "Cap"),
        method: `${snakeCase(stem)}_cap`,
      }
    }
  }

  // Resolve a channel member to a capability (or undefined when untracked).
  function resolve(m, pkg) {
    if (m.kind === "collection") return colCaps[m.key] ? { kind: "collection", ...colCaps[m.key] } : undefined
    if (m.kind === "provider") {
      const sp = selfProv[m.resourceType]
      return sp ? { kind: "selfProvider", ...sp, resourceType: m.resourceType } : { kind: "providerOnly", resourceType: m.resourceType }
    }
    const o = owner(m, familyOf[pkg])
    if (o === "core") return { kind: "core", name: m.name, ...CORE_CAPS[m.name] }
    if (!o) return undefined
    const cap = svcCaps[o]?.[`${m.origin}|${m.name}`]
    return cap ? { kind: "family", ...cap } : undefined
  }

  return { familyRoot, familyOf, colCaps, svcCaps, selfProv, handles, resolve }
}