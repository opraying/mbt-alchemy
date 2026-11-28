#!/usr/bin/env bash
# Verify repository tree invariants for mbt-alchemy:
#   (a) Every @Pkg. reference in hand-written non-test *.mbt has a matching moon.pkg import.
#   (b) Zero `extern "js"` declarations in examples/.
#   (c) Zero non-test `moonbitlang/core/async` (or legacy `moonbitlang/async`) or `opraying/effect/Async` imports outside Async/.
#   (d) Zero stray .ts/.js/.mts/.cjs files outside examples/module/consumer.ts.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

python3 - <<'PY'
import glob
import os
import re
import subprocess
import sys

root = os.path.abspath(".")
errors = []

def parse_moon_pkg_non_test_imports(pkg_file):
    aliases = set()
    raw_paths = []
    with open(pkg_file, "r", encoding="utf-8") as f:
        text = f.read()
    for m in re.finditer(r'import\s*\{(.*?)\}(\s*for\s*"[^"]+")?', text, re.S):
        if m.group(2):
            continue
        body = m.group(1)
        for line in body.splitlines():
            line = re.sub(r'//.*', '', line).strip()
            if not line:
                continue
            am = re.match(r'"([^"]+)"\s+(?:as\s+@?|@)([A-Za-z_][A-Za-z0-9_]*)', line)
            if am:
                raw_paths.append(am.group(1))
                aliases.add(am.group(2))
                continue
            pm = re.match(r'"([^"]+)"', line)
            if pm:
                pkg_path = pm.group(1)
                raw_paths.append(pkg_path)
                aliases.add(pkg_path.rsplit("/", 1)[-1])
    return aliases, raw_paths

def strip_comments_and_strings(src):
    out = []
    for line in src.splitlines():
        stripped = line.lstrip()
        if stripped.startswith("#|") or stripped.startswith("$|") or stripped.startswith("//"):
            continue
        res = []
        i = 0
        n = len(line)
        interp_stack = []
        in_string = False
        while i < n:
            c = line[i]
            if in_string:
                if c == '\\' and i + 1 < n:
                    if line[i + 1] == '{':
                        interp_stack.append(1)
                        in_string = False
                        res.append(' ')
                        i += 2
                        continue
                    i += 2
                    continue
                if c == '"':
                    in_string = False
                    res.append(' ')
                    i += 1
                    continue
                i += 1
                continue
            if c == '/' and i + 1 < n and line[i + 1] == '/':
                break
            if c == '"':
                in_string = True
                res.append(' ')
                i += 1
                continue
            if interp_stack:
                if c == '{':
                    interp_stack[-1] += 1
                elif c == '}':
                    interp_stack[-1] -= 1
                    if interp_stack[-1] == 0:
                        interp_stack.pop()
                        in_string = True
                        res.append(' ')
                        i += 1
                        continue
            res.append(c)
            i += 1
        out.append("".join(res))
    return "\n".join(out)

def has_extern_js_decl(src):
    for line in src.splitlines():
        stripped = line.lstrip()
        if stripped.startswith("#|") or stripped.startswith("$|") or stripped.startswith("//"):
            continue
        i = 0
        n = len(line)
        in_str = False
        esc = False
        while i < n:
            c = line[i]
            if in_str:
                if esc:
                    esc = False
                elif c == "\\":
                    esc = True
                elif c == '"':
                    in_str = False
                i += 1
                continue
            if c == "/" and i + 1 < n and line[i + 1] == "/":
                break
            if c == '"':
                in_str = True
                i += 1
                continue
            if c == "e" and (i == 0 or not (line[i - 1].isalnum() or line[i - 1] == "_")) and re.match(r'extern[ \t]+"js"', line[i:]):
                return True
            i += 1
    return False

IMPLICIT_ALIASES = {"builtin", "debug"}

lib_pkg_files = sorted(glob.glob("*/moon.pkg") + glob.glob("internal/*/moon.pkg"))
example_pkg_files = sorted(glob.glob("examples/*/moon.pkg"))
all_pkg_files = lib_pkg_files + example_pkg_files

checked_mbt = 0
for pkg_file in all_pkg_files:
    pkg_dir = os.path.dirname(pkg_file).replace(os.sep, "/")
    aliases, raw_paths = parse_moon_pkg_non_test_imports(pkg_file)

    if pkg_file in lib_pkg_files and pkg_dir != "Async":
        for p in raw_paths:
            if p in ("moonbitlang/core/async", "moonbitlang/async") or p.startswith(("moonbitlang/core/async/", "moonbitlang/async/")) or p == "opraying/effect/Async":
                errors.append(f'forbidden non-test async import "{p}" in {pkg_file} (only Async/ may import async)')

    for mbt in sorted(glob.glob(os.path.join(pkg_dir, "*.mbt"))):
        base = os.path.basename(mbt)
        if base.endswith(".generated.mbt") or base.endswith("_test.mbt") or base.endswith("_wbtest.mbt"):
            continue
        checked_mbt += 1
        with open(mbt, "r", encoding="utf-8") as f:
            raw = f.read()
        cleaned = strip_comments_and_strings(raw)
        refs = set(re.findall(r'(?<![A-Za-z0-9_])@([A-Za-z_][A-Za-z0-9_]*)\.', cleaned))
        for ref in sorted(refs):
            if ref not in aliases and ref not in IMPLICIT_ALIASES:
                errors.append(f"missing moon.pkg import for @{ref}. in {mbt} (imports: {sorted(aliases)})")

checked_example_mbt = 0
for mbt in sorted(glob.glob("examples/*/*.mbt")):
    checked_example_mbt += 1
    with open(mbt, "r", encoding="utf-8") as f:
        raw = f.read()
    if has_extern_js_decl(raw):
        errors.append(f'forbidden extern "js" in example file: {mbt}')

if os.path.isdir(os.path.join(root, ".git")):
    r = subprocess.run(
        ["git", "ls-files", "--cached", "--others", "--exclude-standard", "--", "*.ts", "*.js", "*.mts", "*.cjs"],
        capture_output=True,
        text=True,
        check=True,
    )
    for rel in r.stdout.splitlines():
        rel = rel.strip()
        if not rel or rel == "examples/module/consumer.ts":
            continue
        if os.path.exists(os.path.join(root, rel)):
            errors.append(f"stray TS/JS file in repository: {rel}")

if errors:
    for e in errors:
        print(f"error: {e}", file=sys.stderr)
    sys.exit(1)

print(f"check-tree: ok ({checked_mbt} hand-written .mbt files across {len(all_pkg_files)} packages, {checked_example_mbt} example .mbt files, 0 async leaks, 0 stray TS/JS files)")
PY
