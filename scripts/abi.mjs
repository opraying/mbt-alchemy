// Single source of truth for MoonBit v0.10.22 (`--target js`) FFI ABI rules in opraying/alchemy.
// Shared by `scripts/gen-alchemy.mjs` and `scripts/check-extern-abi.mjs`.

export const SENTINEL_OPTION_BASES = new Set([
  "Bool",
  "Unit",
  "Char",
  "Byte",
  "Int16",
  "UInt16",
])

export const BOXED_OPTION_BASES = new Set([
  "Double",
  "Float",
])

export const SAFE_UNBOXED_OPTION_BASES = new Set([
  "String",
  "Int",
  "Int32",
  "Int64",
  "UInt64",
  "Bytes",
])

export const FORBIDDEN_EXTERN_CONTAINERS = new Set([
  "Array",
  "ArrayView",
  "ReadOnlyArray",
  "StringView",
  "BytesView",
  "Map",
  "Result",
  "Json",
])

export const DIRECT_FFI_INPUT_PRIMITIVES = new Set([
  "String",
  "Bool",
  "Int",
  "Int32",
  "Double",
  "Bytes",
])

export const DIRECT_FFI_RETURN_PRIMITIVES = new Set([
  "String",
  "Bool",
  "Double",
  "Bytes",
  "Unit",
  "Int64",
])

export const ALWAYS_EXTERNAL_TYPES = new Set([
  "Js",
  "@ffi.Js",
])

export function splitTopLevel(str, sep = ",") {
  const out = []
  let depth = 0
  let cur = ""
  for (let i = 0; i < str.length; i++) {
    const ch = str[i]
    if (ch === "(" || ch === "[" || ch === "{") depth++
    else if (ch === ")" || ch === "]" || ch === "}") depth--
    if (depth === 0 && str.startsWith(sep, i)) {
      out.push(cur)
      cur = ""
      i += sep.length - 1
      continue
    }
    cur += ch
  }
  out.push(cur)
  return out
}

function findTopLevelArrow(typeStr) {
  let depth = 0
  for (let i = 0; i < typeStr.length - 1; i++) {
    const ch = typeStr[i]
    if (ch === "(" || ch === "[" || ch === "{") depth++
    else if (ch === ")" || ch === "]" || ch === "}") depth--
    else if (depth === 0 && ch === "-" && typeStr[i + 1] === ">") {
      return i
    }
  }
  return -1
}

function normalizeTypeText(raw) {
  return String(raw ?? "").replace(/\s+/g, " ").trim()
}

export function unwrapOptionType(raw) {
  const t = normalizeTypeText(raw)
  if (!t) return { isOptional: false, inner: "" }
  if (findTopLevelArrow(t) >= 0) {
    return { isOptional: false, inner: t }
  }
  if (t.endsWith("?")) {
    let inner = t.slice(0, -1).trim()
    if (inner.startsWith("(") && inner.endsWith(")") && !isTupleType(inner)) {
      let depth = 0
      let wrapsWhole = true
      for (let i = 0; i < inner.length; i++) {
        if (inner[i] === "(") depth++
        else if (inner[i] === ")") depth--
        if (depth === 0 && i < inner.length - 1) {
          wrapsWhole = false
          break
        }
      }
      if (wrapsWhole) inner = inner.slice(1, -1).trim()
    }
    return { isOptional: true, inner }
  }
  const mOpt = /^(?:@[A-Za-z0-9_.]+\.)?Option\[([\s\S]+)\]$/.exec(t)
  if (mOpt) {
    return { isOptional: true, inner: mOpt[1].trim() }
  }
  return { isOptional: false, inner: t }
}

export function isTupleType(raw) {
  const t = normalizeTypeText(raw)
  if (!t.startsWith("(") || !t.endsWith(")")) return false
  if (findTopLevelArrow(t) >= 0) return false
  let depth = 0
  for (let i = 0; i < t.length; i++) {
    if (t[i] === "(") depth++
    else if (t[i] === ")") depth--
    if (depth === 0 && i < t.length - 1) return false
  }
  const inner = t.slice(1, -1)
  return splitTopLevel(inner, ",").length >= 2
}

export function parseFunctionType(raw) {
  const t = normalizeTypeText(raw)
  const arrowIdx = findTopLevelArrow(t)
  if (arrowIdx < 0) return { isFn: false, params: [], ret: "" }
  const lhs = t.slice(0, arrowIdx).trim()
  const rhs = t.slice(arrowIdx + 2).trim()
  let params = []
  if (lhs.startsWith("(") && lhs.endsWith(")")) {
    const inner = lhs.slice(1, -1).trim()
    if (inner) {
      params = splitTopLevel(inner, ",").map((p) => p.trim()).filter(Boolean)
    }
  } else if (lhs) {
    params = [lhs]
  }
  return { isFn: true, params, ret: rhs }
}

export function parseTypeHead(raw) {
  const t = normalizeTypeText(raw)
  const bracketIdx = t.indexOf("[")
  const qualified = bracketIdx >= 0 ? t.slice(0, bracketIdx).trim() : t
  const head = qualified.replace(/^@[^.]+\./, "")
  let typeArgs = []
  if (bracketIdx >= 0 && t.endsWith("]")) {
    const inner = t.slice(bracketIdx + 1, -1).trim()
    if (inner) {
      typeArgs = splitTopLevel(inner, ",").map((a) => a.trim()).filter(Boolean)
    }
  }
  return { qualified, head, typeArgs }
}

export function isKnownExternalType(innerType, externalTypes = null) {
  const t = normalizeTypeText(innerType)
  if (ALWAYS_EXTERNAL_TYPES.has(t)) return true
  const { qualified, head } = parseTypeHead(t)
  if (ALWAYS_EXTERNAL_TYPES.has(qualified) || ALWAYS_EXTERNAL_TYPES.has(head)) return true
  if (externalTypes && (externalTypes.has(t) || externalTypes.has(qualified) || externalTypes.has(head))) {
    return true
  }
  return false
}

export function classifyExternType(mbtType, opts = {}) {
  const {
    position = "param",
    externalTypes = null,
    allowRawInt64Param = false,
    allowRawUInt64Param = false,
    allowRawUInt64Return = false,
    allowRawUIntParam = false,
    allowRawInt32Return = false,
    strictExternalOption = false,
  } = opts
  const t = normalizeTypeText(mbtType)
  if (!t) return { allowed: true, code: null, reason: null, offendingType: null }

  const fnInfo = parseFunctionType(t)
  if (fnInfo.isFn) {
    const cbParamPos = position === "param" ? "return" : "param"
    const cbRetPos = position === "param" ? "param" : "return"
    for (const p of fnInfo.params) {
      const res = classifyExternType(p, { ...opts, position: cbParamPos })
      if (!res.allowed) return res
    }
    if (fnInfo.ret) {
      return classifyExternType(fnInfo.ret, { ...opts, position: cbRetPos })
    }
    return { allowed: true, code: null, reason: null, offendingType: null }
  }

  if (isTupleType(t)) {
    return {
      allowed: false,
      code: "tuple_extern",
      reason: `Tuple type \`${t}\` cannot cross \`extern "js"\`; flatten parameters or pack via \`@ffi.Js\`.`,
      offendingType: t,
    }
  }

  const { isOptional, inner } = unwrapOptionType(t)
  if (isOptional) {
    const innerOpt = unwrapOptionType(inner)
    if (innerOpt.isOptional) {
      return {
        allowed: false,
        code: "nested_option",
        reason: `Nested Option type \`${t}\` is boxed in MoonBit JS FFI; pass \`@ffi.Js\`.`,
        offendingType: t,
      }
    }
    const { qualified, head } = parseTypeHead(inner)
    if (SENTINEL_OPTION_BASES.has(head)) {
      return {
        allowed: false,
        code: "sentinel_option",
        reason: `\`${t}\` uses a numeric sentinel for None (-1 or 65536), NOT JS undefined.`,
        offendingType: t,
      }
    }
    if (BOXED_OPTION_BASES.has(head)) {
      return {
        allowed: false,
        code: "boxed_option",
        reason: `\`${t}\` is boxed ({ $tag: 1, _0 } | { $tag: 0 }) and crashes when JS passes undefined.`,
        offendingType: t,
      }
    }
    if (FORBIDDEN_EXTERN_CONTAINERS.has(head)) {
      return {
        allowed: false,
        code: "forbidden_container_option",
        reason: `Container \`${t}\` cannot cross \`extern "js"\`; use FixedArray or @ffi.Js.`,
        offendingType: t,
      }
    }
    if (isKnownExternalType(inner, externalTypes) || strictExternalOption) {
      if (isKnownExternalType(inner, externalTypes)) {
        return {
          allowed: false,
          code: "external_option",
          reason: `\`${t}\` wraps an #external handle and is boxed in MoonBit JS FFI; use @ffi.Js + nullish check.`,
          offendingType: t,
        }
      }
    }
    if (head === "FixedArray") {
      return { allowed: true, code: null, reason: null, offendingType: null }
    }
    if (SAFE_UNBOXED_OPTION_BASES.has(head)) {
      if (position === "return") {
        if (head === "Int" || head === "Int32" || head === "UInt64") {
          return {
            allowed: false,
            code: "unnormalized_int_return",
            reason: `\`${t}\` returns raw JS values without truncation or null guard; return \`@ffi.Js\` instead.`,
            offendingType: t,
          }
        }
      } else {
        if (head === "Int64" && !allowRawInt64Param) {
          return {
            allowed: false,
            code: "raw_int64_param",
            reason: `\`${t}\` crosses JS FFI as unsigned BigInt; normalize via \`@ffi.ffi_i64_out\`.`,
            offendingType: t,
          }
        }
        if (head === "UInt64" && !allowRawUInt64Param) {
          return {
            allowed: false,
            code: "raw_uint64_param",
            reason: `\`${t}\` crosses JS FFI as 64-bit BigInt; convert explicitly.`,
            offendingType: t,
          }
        }
      }
      return { allowed: true, code: null, reason: null, offendingType: null }
    }
    if (/^[a-z]/.test(head) || qualified === head) {
      return {
        allowed: false,
        code: "boxed_unknown_option",
        reason: `\`${t}\` is likely boxed in MoonBit JS FFI; pass \`@ffi.Js\` instead.`,
        offendingType: t,
      }
    }
  }

  const { qualified, head, typeArgs } = parseTypeHead(t)
  if (FORBIDDEN_EXTERN_CONTAINERS.has(head)) {
    return {
      allowed: false,
      code: "forbidden_container",
      reason: `\`${t}\` cannot cross \`extern "js"\`; use \`FixedArray\` or \`@ffi.Js\`.`,
      offendingType: t,
    }
  }
  if (isKnownExternalType(t, externalTypes)) {
    return { allowed: true, code: null, reason: null, offendingType: null }
  }
  if (head === "FixedArray") {
    if (typeArgs.length === 1) {
      const innerCheck = classifyExternType(typeArgs[0], opts)
      if (!innerCheck.allowed) return innerCheck
    }
    return { allowed: true, code: null, reason: null, offendingType: null }
  }
  if (head === "Int64") {
    if (position === "param" && !allowRawInt64Param) {
      return {
        allowed: false,
        code: "raw_int64_param",
        reason: `Raw \`Int64\` parameter crosses JS as unsigned BigInt; normalize via \`@ffi.ffi_i64_out\`.`,
        offendingType: t,
      }
    }
    return { allowed: true, code: null, reason: null, offendingType: null }
  }
  if (head === "UInt" || head === "UInt32") {
    if (position === "param" && !allowRawUIntParam) {
      return {
        allowed: false,
        code: "raw_uint_param",
        reason: `Raw \`${head}\` parameter crosses JS as signed int32; normalize via \`@ffi.ffi_u32_out\`.`,
        offendingType: t,
      }
    }
    if (position === "return" && !allowRawInt32Return) {
      return {
        allowed: false,
        code: "unnormalized_int_return",
        reason: `Raw \`${head}\` return is not normalized by moonc; return \`@ffi.Js\` + \`@ffi.ffi_to_u32\`.`,
        offendingType: t,
      }
    }
    return { allowed: true, code: null, reason: null, offendingType: null }
  }
  if (head === "UInt64") {
    if (position === "param" && !allowRawUInt64Param) {
      return {
        allowed: false,
        code: "raw_uint64_param",
        reason: `Raw \`UInt64\` parameter loses precision on JS number boundaries; pass \`@ffi.Js\` or normalize.`,
        offendingType: t,
      }
    }
    if (position === "return" && !allowRawUInt64Return) {
      return {
        allowed: false,
        code: "raw_uint64_return",
        reason: `Raw \`UInt64\` return requires BigInt decoding.`,
        offendingType: t,
      }
    }
    return { allowed: true, code: null, reason: null, offendingType: null }
  }
  if (head === "Int" || head === "Int32") {
    if (position === "return" && !allowRawInt32Return) {
      return {
        allowed: false,
        code: "unnormalized_int_return",
        reason: `Raw \`${head}\` return from \`extern "js"\` is not truncated by moonc; return \`@ffi.Js\` and normalize via \`@ffi.ffi_to_int32\`.`,
        offendingType: t,
      }
    }
    return { allowed: true, code: null, reason: null, offendingType: null }
  }
  if (DIRECT_FFI_INPUT_PRIMITIVES.has(head) || (position === "return" && DIRECT_FFI_RETURN_PRIMITIVES.has(head))) {
    return { allowed: true, code: null, reason: null, offendingType: null }
  }
  if (/^[A-Za-z][A-Za-z0-9_]*$/.test(head) && head.length <= 2) {
    return {
      allowed: false,
      code: "generic_type_param",
      reason: `Generic type parameter \`${t}\` cannot cross \`extern "js"\` directly; use \`@ffi.Js\`.`,
      offendingType: t,
    }
  }
  return { allowed: true, code: null, reason: null, offendingType: null }
}
