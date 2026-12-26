#!/usr/bin/env python3
"""Untyped GDScript declarations on the lines a branch adds (Godot's own warning).

Godot's `UNTYPED_DECLARATION` warning (a `var`, parameter, `for` variable or
function return with no static type; the docs call it the warning for "always
use static types") is off by default.
Turned on for the whole project it would flag about 27,000 spots in 750 files
on main (2026-12-26) and every open branch would meet them, and a mass edit to
add the types would conflict with every open pull request.
So this tool asks Godot for the warning on the .gd files a branch changes, and
reports only those that land on a line the branch adds.
Nothing in `project.godot` changes, so the editor and the game's own log stay as
they are.

How it asks: Godot 4.8 prints a script's warnings only when they are turned
into errors, so a temporary `override.cfg` (git-ignored; put back as it was)
sets `debug/gdscript/warnings/untyped_declaration=2`, and
`godot --headless --check-only -s res://FILE` parses each changed file in a
fraction of a second.
The lines Godot names are then matched against `git diff -U0` of the branch.
No import is needed first; errors about other classes not being found (no
class cache) are ignored, only the "Warning treated as error" lines count.

The result is a note on each line, never a failure, unless --strict is given:
the house habit is `:=` and many `for` loops and lambdas have no types, so
making it a hard gate is for Block or Kyle to decide.

Usage (from the repository root, with `godot` 4.8 on the path or GODOT set):
  python3 tools/lint/untyped_new_lines.py                 # against origin/main
  python3 tools/lint/untyped_new_lines.py --base HEAD^1   # CI: PR merge commit
  python3 tools/lint/untyped_new_lines.py --strict        # exit 1 when any is found
"""

import argparse
import os
import re
import shutil
import subprocess
import sys

IN_CI = os.environ.get("GITHUB_ACTIONS") == "true"
OVERRIDE = "override.cfg"
SETTING = "[debug]\ngdscript/warnings/untyped_declaration=2\n"
MESSAGE = re.compile(r"Parse Error: (.*) \(Warning treated as error\.\)")
AT = re.compile(r"at: GDScript::reload \(res://(.+):(\d+)\)")
HUNK = re.compile(r"^@@ -\d+(?:,\d+)? \+(\d+)(?:,(\d+))? @@")


def git(*args):
    return subprocess.run(["git", *args], check=True, capture_output=True, text=True).stdout


def added_lines(base, path):
    """Line numbers in the file at HEAD that the branch added or changed."""
    out = git("diff", "-U0", "-M", "--diff-filter=AMR", base, "HEAD", "--", path)
    lines = set()
    for row in out.splitlines():
        match = HUNK.match(row)
        if match:
            start = int(match.group(1))
            count = 1 if match.group(2) is None else int(match.group(2))
            lines.update(range(start, start + count))
    return lines


def changed_gd_files(base):
    out = git("diff", "--name-only", "-M", "--diff-filter=AMR", base, "HEAD", "--", "*.gd")
    return [p for p in out.splitlines() if os.path.exists(p)]


def untyped_in(godot, path):
    """(line, message) for each untyped declaration Godot reports in a file."""
    run = subprocess.run(
        [godot, "--headless", "--path", ".", "--check-only", "-s", f"res://{path}"],
        capture_output=True, text=True, timeout=120,
    )
    found = []
    pending = None
    for row in (run.stdout + run.stderr).splitlines():
        match = MESSAGE.search(row)
        if match:
            pending = match.group(1)
            continue
        at = AT.search(row)
        if at and pending is not None and at.group(1) == path:
            found.append((int(at.group(2)), pending))
        pending = None
    return found


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--base", default="origin/main")
    parser.add_argument("--strict", action="store_true")
    args = parser.parse_args()
    godot = os.environ.get("GODOT") or shutil.which("godot")
    if not godot:
        for name in sorted(os.listdir(os.path.expanduser("~/godot"))) if os.path.isdir(os.path.expanduser("~/godot")) else []:
            if name.startswith("Godot_v4.8") and not name.endswith(".zip"):
                godot = os.path.expanduser(f"~/godot/{name}")
    if not godot:
        print("untyped check: Godot 4.8 not found (put it on the path or set GODOT).")
        return 0
    files = changed_gd_files(args.base)
    if not files:
        print("untyped check: no .gd files changed.")
        return 0
    backup = None
    if os.path.exists(OVERRIDE):
        backup = open(OVERRIDE, "rb").read()
    try:
        with open(OVERRIDE, "w", encoding="utf-8") as handle:
            handle.write(SETTING if backup is None else backup.decode("utf-8") + "\n" + SETTING)
        total = 0
        report = []
        for path in files:
            wanted = added_lines(args.base, path)
            for line, message in untyped_in(godot, path):
                if line in wanted:
                    total += 1
                    text = f"{message} (Godot's untyped_declaration warning; give it a type, e.g. `var x: int = ...`)"
                    if IN_CI:
                        print(f"::warning file={path},line={line}::{text}")
                    else:
                        print(f"{path}:{line}: {text}")
                    report.append(f"- `{path}:{line}`: {message}")
    finally:
        if backup is None:
            os.remove(OVERRIDE)
        else:
            with open(OVERRIDE, "wb") as handle:
                handle.write(backup)
    summary = os.environ.get("GITHUB_STEP_SUMMARY")
    if summary:
        with open(summary, "a", encoding="utf-8") as handle:
            handle.write(f"### Untyped declarations on added lines: {total}\n")
            handle.write("\n".join(report[:200]) + "\n")
    print(f"untyped check: {total} untyped declaration(s) on the lines this branch adds, in {len(files)} changed file(s).")
    return 1 if (args.strict and total) else 0


if __name__ == "__main__":
    sys.exit(main())
