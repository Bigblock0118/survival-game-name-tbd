#!/usr/bin/env python3
"""Known GDScript traps listed in CLAUDE.md ("Engine and code"). With --strict it is a gate.

Run it from the repository root:

    python3 tools/lint/known_traps.py            # scan scripts/, tests/ and tools/ and print findings
    python3 tools/lint/known_traps.py --strict   # print only the gating findings, exit 1 if any
    python3 tools/lint/known_traps.py --json     # the same, as JSON

CI runs `--strict` in the Smoke test's `changes` job, and the edit hook
(`.claude/hooks/check_gd.sh`) runs `--strict --file FILE` (Block, 2026-12-28).
Every group but static_var gates.
A line that is meant can opt out with `# known_traps:ignore` on it or on the line before.

Patterns reported:

* get_meta_null: `get_meta(key, null)` — a `null` default counts as no default in Godot 4
  and errors when the key is missing. Use `get_meta(key) if has_meta(key) else null`, or a
  non-null default such as `{}`.
* typed_array_ternary: a typed `Array[T]` assigned from a ternary (`if ... else ...`),
  which can yield an untyped Array. Assign first, then reassign in an `if`.
* inferred_variant: `var x := ...` from a Dictionary or untyped Array read (inferred from
  nearby declarations or string keys), `.get()` / `.get_meta()` / `.pop_back()` /
  `.pop_front()` / `.front()` / `.back()` / `.pick_random()`, or a direct call to a
  function declared `-> Variant`. Give it an explicit type, `as Type`, or `int(...)`.
* builtin_static_name: a `static func` named after a built-in `Object`, `RefCounted`,
  `Resource`, `Script` or `GDScript` method (method list taken from Godot 4.8's
  `ClassDB.class_get_method_list(..., true)`). Calling `Class.name(...)` can dispatch to
  the engine method instead (for example `Traps.set_name()` hit `Resource.set_name()` and
  returned `null`).
* static_var (informational): `static var` declarations on `class_name` scripts, which can
  be re-initialised when another script first touches them. Shared tables belong in
  `Engine` metadata behind accessors; lazy caches (especially renderer resources) are fine.

The checks are heuristics: without `--strict` it only reports (always exits 0).
"""

import argparse
import glob
import json
import os
import re
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
GROUPS = ["get_meta_null", "typed_array_ternary", "inferred_variant", "builtin_static_name", "static_var"]
# What --strict fails on; static_var is a list to read, not a fault.
GATING = GROUPS[:-1]
SCANNED = ("scripts", "tests", "tools")
IGNORE = "known_traps:ignore"

# Built-in methods from Godot 4.8 ClassDB.class_get_method_list(cls, true).
BUILTIN_SCRIPT_METHODS = frozenset({
    # Object
    "_get", "_get_property_list", "_init", "_iter_get", "_iter_init", "_iter_next",
    "_notification", "_property_can_revert", "_property_get_revert", "_set",
    "_to_string", "_validate_property", "add_user_signal", "call", "call_deferred",
    "callv", "can_translate_messages", "cancel_free", "connect", "disconnect",
    "emit_signal", "free", "get", "get_class", "get_incoming_connections",
    "get_indexed", "get_instance_id", "get_meta", "get_meta_list",
    "get_method_argument_count", "get_method_list", "get_property_list",
    "get_script", "get_signal_connection_list", "get_signal_list",
    "get_translation_domain", "has_connections", "has_meta", "has_method",
    "has_signal", "has_user_signal", "is_blocking_signals", "is_class",
    "is_connected", "is_queued_for_deletion", "notification",
    "notify_property_list_changed", "property_can_revert", "property_get_revert",
    "remove_meta", "remove_user_signal", "set", "set_block_signals",
    "set_deferred", "set_indexed", "set_message_translation", "set_meta",
    "set_script", "set_translation_domain", "to_string", "tr", "tr_n",
    # RefCounted
    "get_reference_count", "init_ref", "reference", "unreference",
    # Resource
    "_get_rid", "_reset_state", "_set_path_cache", "_setup_local_to_scene",
    "copy_from_resource", "duplicate", "duplicate_deep", "emit_changed",
    "generate_scene_unique_id", "get_id_for_path", "get_local_scene", "get_name",
    "get_path", "get_rid", "get_scene_unique_id", "is_built_in",
    "is_local_to_scene", "reset_state", "set_id_for_path", "set_local_to_scene",
    "set_name", "set_path", "set_path_cache", "set_scene_unique_id",
    "setup_local_to_scene", "take_over_path",
    # Script
    "can_instantiate", "get_base_script", "get_global_name",
    "get_instance_base_type", "get_property_default_value", "get_rpc_config",
    "get_script_constant_map", "get_script_method_list",
    "get_script_property_list", "get_script_signal_list", "get_source_code",
    "has_script_method", "has_script_signal", "has_source_code", "instance_has",
    "is_abstract", "is_tool", "reload", "set_source_code",
    # GDScript
    "new",
})

RE_CLASS_NAME = re.compile(r"^\s*class_name\s+(\w+)")
RE_FUNC = re.compile(r"^\s*(static\s+)?func\s+(\w+)\s*\([^)]*\)\s*(?:->\s*(\S+))?\s*:")
RE_STATIC_FUNC = re.compile(r"^\s*static\s+func\s+(\w+)\s*\(")
RE_STATIC_VAR = re.compile(r"^\s*static\s+var\s+(\w+)")
RE_GET_META_NULL = re.compile(r"\bget_meta\s*\([^)]*?,\s*null\s*\)", re.S)
RE_TYPED_ARRAY_ASSIGN = re.compile(r":\s*Array\s*\[[^\]]+\]\s*=")
RE_INFER_VAR = re.compile(r"^\s*var\s+(\w+)\s*:=\s*(.+)$")
RE_CALL_CLS = re.compile(r"^([A-Z]\w*)\.(\w+)\s*\(")
RE_CALL_SELF = re.compile(r"^(\w+)\s*\(")
RE_SUBSCRIPT_READ = re.compile(r"^([A-Za-z_]\w*)\s*\[.+\]$")
RE_VARIANT_METHOD = re.compile(r"^.+\.(get|get_meta|pop_back|pop_front|front|back|pick_random)\s*\(")
RE_UNTYPED_CONTAINER_DECL = re.compile(
    r"^\s*(?:static\s+)?var\s+(\w+)\s*(?::\s*(Dictionary|Array)\b(?!\s*\[)|(?::\s*Variant\b)?\s*=\s*(\{|\[)|:=\s*(\{|\[))"
)
RE_PARAM_CONTAINER = re.compile(r"\b(\w+)\s*:\s*(Dictionary|Array)\b(?!\s*\[)")


def strip_comments_keep_strings(line):
    """Replace `# ...` comments outside strings with empty text."""
    in_s = None
    i = 0
    while i < len(line):
        c = line[i]
        if in_s:
            if c == "\\" and i + 1 < len(line):
                i += 2
                continue
            if c == in_s:
                in_s = None
        else:
            if c == "#":
                return line[:i]
            if c in ('"', "'"):
                in_s = c
        i += 1
    return line


def strip_comments_and_strings(line):
    """Blank out string literals and remove comments outside strings."""
    out = []
    in_s = None
    i = 0
    while i < len(line):
        c = line[i]
        if in_s:
            if c == "\\" and i + 1 < len(line):
                out.append("  ")
                i += 2
                continue
            if c == in_s:
                in_s = None
            out.append(" ")
        else:
            if c == "#":
                break
            if c in ('"', "'"):
                in_s = c
                out.append(" ")
            else:
                out.append(c)
        i += 1
    return "".join(out)


def single_call_ends_at_end(expr, lparen_idx):
    depth = 0
    for i in range(lparen_idx, len(expr)):
        if expr[i] == "(":
            depth += 1
        elif expr[i] == ")":
            depth -= 1
            if depth == 0:
                return i == len(expr) - 1
    return False


def has_top_level_as(expr):
    depth = 0
    in_s = None
    i = 0
    n = len(expr)
    while i < n:
        c = expr[i]
        if in_s:
            if c == "\\" and i + 1 < n:
                i += 2
                continue
            if c == in_s:
                in_s = None
        else:
            if c in ('"', "'"):
                in_s = c
            elif c in "([{":
                depth += 1
            elif c in ")]}":
                depth = max(0, depth - 1)
            elif depth == 0 and expr[i:i + 4] == " as ":
                return True
        i += 1
    return False


def collect_signatures(files):
    """Map (class_name, func) and (file, func) to declared return types."""
    static_ret = {}
    file_func_ret = {}
    file_class = {}
    for path in files:
        rel = os.path.relpath(path, ROOT).replace(os.sep, "/")
        cn = None
        with open(path, encoding="utf-8") as fh:
            for raw in fh:
                code = strip_comments_and_strings(raw.rstrip("\r\n"))
                mc = RE_CLASS_NAME.match(code)
                if mc:
                    cn = mc.group(1)
                    file_class[rel] = cn
                mf = RE_FUNC.match(code)
                if mf:
                    is_static, name, ret = bool(mf.group(1)), mf.group(2), mf.group(3) or ""
                    file_func_ret[(rel, name)] = ret
                    if is_static and cn:
                        static_ret[(cn, name)] = ret
    return static_ret, file_func_ret, file_class


def scan(only=None):
    """Findings in every scanned file, or only in the paths in `only` (all files still give the signatures)."""
    files = []
    for folder in SCANNED:
        files += glob.glob(os.path.join(ROOT, folder, "**", "*.gd"), recursive=True)
    files.sort()
    static_ret, file_func_ret, file_class = collect_signatures(files)
    findings = {g: [] for g in GROUPS}

    checked = 0
    for path in files:
        rel = os.path.relpath(path, ROOT).replace(os.sep, "/")
        if only is not None and rel not in only:
            continue
        checked += 1
        with open(path, encoding="utf-8") as fh:
            raw_lines = fh.readlines()
        lines = [r.rstrip("\r\n") for r in raw_lines]

        # 1. get_meta(key, null) — strip comments/strings per line, keep string contents for args
        cleaned_text = "\n".join(strip_comments_keep_strings(ln) for ln in lines)
        for m in RE_GET_META_NULL.finditer(cleaned_text):
            ln_no = cleaned_text[:m.start()].count("\n") + 1
            findings["get_meta_null"].append({
                "file": rel,
                "line": ln_no,
                "code": lines[ln_no - 1].strip(),
            })

        # Track class-level and function-level untyped Array / Dictionary names
        class_containers = set()
        func_containers = set()
        in_func = False
        cn = file_class.get(rel)

        for idx, raw_line in enumerate(lines):
            ln_no = idx + 1
            code = strip_comments_and_strings(raw_line)
            code_with_str = strip_comments_keep_strings(raw_line)
            stripped = code.strip()
            if not stripped:
                continue

            # Track scope
            mf = RE_FUNC.match(code)
            if mf:
                in_func = True
                func_containers = {m.group(1) for m in RE_PARAM_CONTAINER.finditer(code)}
            elif raw_line and not raw_line[0].isspace():
                in_func = False
                func_containers = set()

            # Track untyped Array / Dictionary declarations
            mc = RE_UNTYPED_CONTAINER_DECL.match(code)
            if mc:
                if in_func:
                    func_containers.add(mc.group(1))
                else:
                    class_containers.add(mc.group(1))

            # 2. Typed Array[T] from a ternary
            if RE_TYPED_ARRAY_ASSIGN.search(code):
                joined = code
                if joined.rstrip().endswith("\\") and idx + 1 < len(lines):
                    joined += " " + strip_comments_and_strings(lines[idx + 1])
                if re.search(r"\bif\b.*\belse\b", joined):
                    findings["typed_array_ternary"].append({
                        "file": rel,
                        "line": ln_no,
                        "code": raw_line.strip(),
                    })

            # 3. := from Dictionary/untyped Array read or Variant-returning function
            mv = RE_INFER_VAR.match(code)
            if mv:
                rhs = mv.group(2).strip()
                rhs_str = code_with_str.split(":=", 1)[1].strip()
                reason = None
                if not has_top_level_as(rhs):
                    mcls = RE_CALL_CLS.match(rhs)
                    mself = RE_CALL_SELF.match(rhs)
                    if mcls and single_call_ends_at_end(rhs, rhs.find("(")):
                        if static_ret.get((mcls.group(1), mcls.group(2))) == "Variant":
                            reason = f"call to {mcls.group(1)}.{mcls.group(2)}() -> Variant"
                    elif mself and single_call_ends_at_end(rhs, rhs.find("(")):
                        if file_func_ret.get((rel, mself.group(1))) == "Variant":
                            reason = f"call to {mself.group(1)}() -> Variant"
                    if reason is None:
                        mvm = RE_VARIANT_METHOD.match(rhs)
                        if mvm and single_call_ends_at_end(rhs, rhs.find("(", mvm.start(1))):
                            reason = f".{mvm.group(1)}() returns Variant"
                    if reason is None:
                        msub = RE_SUBSCRIPT_READ.match(rhs)
                        if msub:
                            container = msub.group(1)
                            if re.match(r"^[A-Za-z_]\w*\s*\[\s*[\"']", rhs_str):
                                reason = "Dictionary key subscript"
                            elif container in func_containers or container in class_containers:
                                reason = f"untyped container read ({container}[...])"
                if reason is not None:
                    findings["inferred_variant"].append({
                        "file": rel,
                        "line": ln_no,
                        "reason": reason,
                        "code": raw_line.strip(),
                    })

            # 4. static func named after a built-in Object/RefCounted/Resource/Script/GDScript method
            msf = RE_STATIC_FUNC.match(code)
            if msf and msf.group(1) in BUILTIN_SCRIPT_METHODS:
                findings["builtin_static_name"].append({
                    "file": rel,
                    "line": ln_no,
                    "name": msf.group(1),
                    "code": raw_line.strip(),
                })

            # 5. static var on class_name scripts (informational)
            if cn:
                msv = RE_STATIC_VAR.match(code)
                if msv:
                    findings["static_var"].append({
                        "file": rel,
                        "line": ln_no,
                        "class_name": cn,
                        "code": raw_line.strip(),
                    })

    ignored = {}
    for group in GATING:
        kept = []
        for row in findings[group]:
            if row["file"] not in ignored:
                ignored[row["file"]] = ignored_lines(os.path.join(ROOT, row["file"]))
            if row["line"] not in ignored[row["file"]]:
                kept.append(row)
        findings[group] = kept

    return {"files_scanned": checked, "findings": findings}


def ignored_lines(path):
    """Line numbers opted out: the line with the mark and the one after it."""
    out = set()
    with open(path, encoding="utf-8") as fh:
        for n, line in enumerate(fh, 1):
            if IGNORE in line:
                out.update((n, n + 1))
    return out


def main():
    ap = argparse.ArgumentParser(description="Report known GDScript traps from CLAUDE.md.")
    ap.add_argument("--json", action="store_true", help="print the report as JSON")
    ap.add_argument("--strict", action="store_true", help="print only the gating findings and exit 1 if there are any")
    ap.add_argument("--file", action="append", default=[], help="only findings in this file (may be repeated)")
    args = ap.parse_args()
    only = None
    if args.file:
        only = {os.path.relpath(os.path.realpath(f), os.path.realpath(ROOT)).replace(os.sep, "/") for f in args.file}
    report = scan(only)
    failed = args.strict and any(report["findings"][g] for g in GATING)
    if args.json:
        json.dump(report, sys.stdout, indent=1, sort_keys=True)
        print()
        return 1 if failed else 0
    labels = {
        "get_meta_null": "get_meta(key, null)",
        "typed_array_ternary": "Typed Array[T] from ternary",
        "inferred_variant": ":= from Dictionary, untyped Array, or Variant-returning call",
        "builtin_static_name": "static func shadowing Object/RefCounted/Resource/Script method",
        "static_var": "static var on class_name scripts (list only; lazy caches are fine)",
    }
    if args.strict:
        if not failed:
            print(f"known traps: none in {report['files_scanned']} files")
            return 0
        print("known traps found (CLAUDE.md, \"Engine and code\"); fix them, or mark a line that is meant"
              " with # known_traps:ignore")
    else:
        print(f"Known GDScript traps across {report['files_scanned']} files")
    for group in (GATING if args.strict else GROUPS):
        rows = report["findings"][group]
        if args.strict and not rows:
            continue
        print(f"\n{labels[group]}: {len(rows)}")
        for row in rows:
            extra = ""
            if "reason" in row:
                extra = f" [{row['reason']}]"
            elif "class_name" in row:
                extra = f" [{row['class_name']}]"
            print(f"  {row['file']}:{row['line']}{extra}: {row['code']}")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
