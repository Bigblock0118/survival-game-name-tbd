#!/usr/bin/env python3
"""Question-number check for docs-only pull requests.

A pull request that changes only docs skips the Godot jobs in CI (decided by
Block, 2026-12-22), so the smoke test's question check
(tests/smoke_question_numbers.gd) doesn't run for it. This reads the question
files the same way and fails if the pull request uses a number twice that the
base branch didn't. Numbers already used twice on the base are left alone,
as the smoke test's KNOWN_TWICE list leaves them.

Usage: question_numbers.py BASE_REF   (run from the repository root)
"""
import os
import re
import subprocess
import sys

DIR = "docs/questions"
LINE = re.compile(r"^(?:[-*] +)?(?:\*\*)?(\d{1,4})\. +\S")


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


def main():
    head = head_files()
    base = twice(base_files(sys.argv[1]))
    new = {n: fs for n, fs in twice(head).items() if base.get(n) != fs}
    print("question files: %d, numbers used twice on the base: %d" % (len(head), len(base)))
    if new:
        print("Question numbers used twice by this change (take the next free block of ten and renumber the new ones):")
        for n in sorted(new):
            print("  %d: %s" % (n, ", ".join(new[n])))
        return 1
    print("no new question number is used twice")
    return 0


if __name__ == "__main__":
    sys.exit(main())
