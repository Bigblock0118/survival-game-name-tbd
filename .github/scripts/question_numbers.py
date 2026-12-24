#!/usr/bin/env python3
"""Question-number check for docs-only pull requests.

A pull request that changes only docs skips the Godot jobs in CI (decided by
Block, 2026-12-22), so the smoke test's question check
(tests/smoke_question_numbers.gd) doesn't run for it. This reads the question
files the same way and fails if the pull request uses a number twice that the
base branch didn't. Numbers already used twice on the base are left alone,
as the smoke test's KNOWN_TWICE list leaves them.

Since 2026-12-24 a new question takes its number from its pull request
(pull request 812's questions are 81201 to 81299, in q81200-<topic>.md), so
two branches can't pick the same one. Given the pull request's number and a
file listing the paths it adds, this also fails when a question file the pull
request adds uses a number from another pull request's hundred. A new file
with an older, shorter number is let through with a note: pull requests
opened before the rule keep theirs.

Usage: question_numbers.py BASE_REF [PR_NUMBER ADDED_PATHS_FILE]
(run from the repository root)
"""
import os
import re
import subprocess
import sys

DIR = "docs/questions"
LINE = re.compile(r"^(?:[-*] +)?(?:\*\*)?(\d{1,6})\. +\S")
# Below this a number is one of the older ones, claimed in blocks of ten.
FIRST_PR_NUMBER = 10000


def numbers_in(text):
    return [int(m.group(1)) for m in (LINE.match(l) for l in text.split("\n")) if m]


def is_question_file(name):
    return name.startswith("q") and name.endswith(".md")


def twice(files):
    """{number: sorted files} for every number used more than once."""
    used = {}
    for name, text in files.items():
        for n in numbers_in(text):
            used.setdefault(n, []).append(name)
    return {n: sorted(fs) for n, fs in used.items() if len(fs) > 1}


def head_files():
    return {f: open(os.path.join(DIR, f), encoding="utf-8").read()
            for f in sorted(os.listdir(DIR)) if is_question_file(f)}


def base_files(ref):
    names = subprocess.run(["git", "ls-tree", "--name-only", ref, DIR + "/"],
                           check=True, capture_output=True, text=True).stdout.split()
    out = {}
    for path in names:
        name = os.path.basename(path)
        if is_question_file(name):
            out[name] = subprocess.run(["git", "show", ref + ":" + path], check=True,
                                       capture_output=True, text=True).stdout
    return out


def outside_block(added, pr):
    """(wrong, older): numbers in the added files that belong to another pull
    request's hundred, and older-style numbers (allowed, noted)."""
    wrong, older = [], []
    for name in sorted(added):
        for n in numbers_in(added[name]):
            if n < FIRST_PR_NUMBER:
                older.append((n, name))
            elif n // 100 != pr:
                wrong.append((n, name))
    return wrong, older


def main():
    head = head_files()
    base = twice(base_files(sys.argv[1]))
    new = {n: fs for n, fs in twice(head).items() if base.get(n) != fs}
    print("question files: %d, numbers used twice on the base: %d" % (len(head), len(base)))
    failed = False
    if new:
        print("Question numbers used twice by this change (number the new ones from this "
              "pull request's number: pull request 812's are 81201, 81202...):")
        for n in sorted(new):
            print("  %d: %s" % (n, ", ".join(new[n])))
        failed = True
    else:
        print("no new question number is used twice")
    pr = int(sys.argv[2]) if len(sys.argv) > 3 and sys.argv[2].isdigit() else 0
    if pr:
        paths = set(open(sys.argv[3], encoding="utf-8").read().split("\n"))
        added = {f: t for f, t in head.items() if DIR + "/" + f in paths}
        wrong, older = outside_block(added, pr)
        if older:
            print("note: %d new question(s) use older-style numbers (kept for pull requests "
                  "opened before 2026-12-24); new ones are %d01 to %d99"
                  % (len(older), pr, pr))
        if wrong:
            print("Questions in new files numbered from another pull request's hundred "
                  "(this one's are %d01 to %d99):" % (pr, pr))
            for n, name in wrong:
                print("  %d: %s" % (n, name))
            failed = True
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
