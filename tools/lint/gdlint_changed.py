#!/usr/bin/env python3
"""GDScript lint for the files a branch changes: only new problems fail.

Runs GDScript Toolkit's linter (gdlint, `pip install gdtoolkit==4.8.0`) with
the settings in tools/lint/gdlintrc on every .gd file the branch adds,
changes or renames, and on the same file as it was at the base. A problem
fails the run only when the branch has more of it than the base had, counted
per file by rule and message (not by line, so moving code doesn't count).
Problems already on main are listed with --all but never fail.

gdtoolkit's parser lags behind Godot's (it can't read a one-line lambda with
an `if` in it, for one). A file it can't parse is reported as a warning and
skipped; Godot's own parser, in the smoke test, is the gate for that.

Usage (from the repository root):
  python3 tools/lint/gdlint_changed.py                 # against origin/main
  python3 tools/lint/gdlint_changed.py --base HEAD^1   # CI: PR merge commit
  python3 tools/lint/gdlint_changed.py --all           # report every file, never fails

A line can opt out of one rule with a comment gdlint understands, e.g.
`# gdlint:ignore = unused-variable` on the line before it.
"""

import argparse
import os
import subprocess
import sys
from collections import Counter

import lark
import lark.indenter
import yaml
from gdtoolkit.linter import DEFAULT_CONFIG, lint_code

HERE = os.path.dirname(os.path.abspath(__file__))
CONFIG_PATH = os.path.join(HERE, "gdlintrc")
IN_CI = os.environ.get("GITHUB_ACTIONS") == "true"


def load_config():
    with open(CONFIG_PATH, "r", encoding="utf-8") as handle:
        config = yaml.safe_load(handle.read()) or {}
    for key, value in DEFAULT_CONFIG.items():
        config.setdefault(key, value)
    return config


def git(*args):
    return subprocess.run(
        ["git", *args], check=True, capture_output=True, text=True
    ).stdout


def base_text(base, path):
    try:
        return git("show", f"{base}:{path}")
    except subprocess.CalledProcessError:
        return None


def lint(text, config):
    """Problems in the text, or None when gdtoolkit can't parse it."""
    try:
        return lint_code(text, config)
    except (lark.exceptions.LarkError, lark.indenter.DedentError):
        return None


def key(problem):
    return (problem.name, problem.description)


def changed_files(base):
    """(base path or None, head path) for each .gd file the branch adds or changes."""
    out = git("diff", "--name-status", "-M", "--diff-filter=AMR", base, "HEAD", "--", "*.gd")
    pairs = []
    for line in out.splitlines():
        parts = line.split("\t")
        status = parts[0]
        if status.startswith("R"):
            pairs.append((parts[1], parts[2]))
        elif status == "A":
            pairs.append((None, parts[1]))
        else:
            pairs.append((parts[1], parts[1]))
    return pairs


def annotate(level, path, line, text):
    if IN_CI:
        print(f"::{level} file={path},line={line}::{text}")
    else:
        print(f"{path}:{line}: {level}: {text}")


def summary(lines):
    path = os.environ.get("GITHUB_STEP_SUMMARY")
    if path:
        with open(path, "a", encoding="utf-8") as handle:
            handle.write("\n".join(lines) + "\n")


def run_all(config):
    files = git("ls-files", "*.gd").splitlines()
    counts = Counter()
    unparsed = []
    for path in files:
        with open(path, "r", encoding="utf-8") as handle:
            problems = lint(handle.read(), config)
        if problems is None:
            unparsed.append(path)
            continue
        for problem in sorted(problems, key=lambda p: p.line):
            counts[problem.name] += 1
            print(f"{path}:{problem.line}: {problem.description} ({problem.name})")
    print()
    print(f"{len(files)} files, {sum(counts.values())} problems already there (none fail CI):")
    for name, count in counts.most_common():
        print(f"  {count:6d}  {name}")
    if unparsed:
        print(f"gdtoolkit can't parse {len(unparsed)} files (Godot can): " + ", ".join(unparsed))
    return 0


def run_changed(base, config):
    pairs = changed_files(base)
    if not pairs:
        print("gdlint: no .gd files changed.")
        return 0
    new_total = 0
    old_total = 0
    skipped = []
    report = []
    for old_path, path in pairs:
        with open(path, "r", encoding="utf-8") as handle:
            head = lint(handle.read(), config)
        if head is None:
            skipped.append(path)
            annotate("warning", path, 1,
                     "gdlint can't parse this file (gdtoolkit's parser lags Godot's), so it wasn't linted.")
            continue
        before = Counter()
        base_unparsed = False
        if old_path is not None:
            text = base_text(base, old_path)
            base_problems = lint(text, config) if text is not None else []
            if base_problems is None:
                # Nothing to compare with: show what is there, but don't fail on it.
                base_unparsed = True
                base_problems = []
            before = Counter(key(p) for p in base_problems)
        seen = Counter()
        for problem in sorted(head, key=lambda p: p.line):
            k = key(problem)
            seen[k] += 1
            if base_unparsed:
                old_total += 1
                annotate("warning", path, problem.line,
                         f"{problem.description} ({problem.name}); the base version couldn't be parsed to compare")
            elif seen[k] > before[k]:
                new_total += 1
                annotate("error", path, problem.line,
                         f"{problem.description} ({problem.name})")
                report.append(f"- `{path}:{problem.line}` {problem.description} (`{problem.name}`)")
            else:
                old_total += 1
    print()
    print(f"gdlint: {len(pairs)} changed .gd files, {new_total} new problems, "
          f"{old_total} already on the base (not failed), {len(skipped)} not parsed.")
    lines = ["## GDScript lint (gdlint, changed files only)", ""]
    lines.append(f"{len(pairs)} changed .gd files: **{new_total} new problems**, "
                 f"{old_total} already there before this branch (not failed).")
    if report:
        lines += ["", *report]
    if skipped:
        lines += ["", "Not linted (gdtoolkit's parser can't read them; Godot's can): "
                  + ", ".join(f"`{p}`" for p in skipped)]
    if new_total:
        lines += ["", "Fix them, or add `# gdlint:ignore = RULE` on the line before one "
                  "that is meant (settings: `tools/lint/gdlintrc`)."]
    summary(lines)
    return 1 if new_total else 0


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--base", help="git ref to compare with (default: merge base with origin/main)")
    parser.add_argument("--all", action="store_true", help="lint every .gd file and report; never fails")
    args = parser.parse_args()
    root = git("rev-parse", "--show-toplevel").strip()
    os.chdir(root)
    config = load_config()
    if args.all:
        return run_all(config)
    base = args.base or git("merge-base", "origin/main", "HEAD").strip()
    return run_changed(base, config)


if __name__ == "__main__":
    sys.exit(main())
