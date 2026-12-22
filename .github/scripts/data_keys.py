#!/usr/bin/env python3
"""Refuse a key used twice in one JSON object (question 2200, Block, 2026-12-22).

Godot's JSON reader keeps the last of two equal keys without a word, and the
data files key items, recipes and materials by id in one object. Two branches
that add the same id in different places both merge cleanly, and one entry
silently replaces the other; this check makes that a red CI run instead.

Reads every JSON file git tracks (data/*.json, assets/**/*.json and the rest)
and fails on a duplicate key or a file that doesn't parse.

Usage: data_keys.py [FILE ...]   (run from the repository root; no files =
every tracked *.json)
"""
import json
import subprocess
import sys


def check(path):
    """Returns a list of problems in one file."""
    found = []

    def pairs(items):
        seen = set()
        for key, _ in items:
            if key in seen:
                found.append(key)
            seen.add(key)
        return dict(items)

    try:
        with open(path, encoding="utf-8") as f:
            json.load(f, object_pairs_hook=pairs)
    except ValueError as e:
        return ["doesn't parse: %s" % e]
    return ['key "%s" is used twice in one object' % k for k in found]


def main(argv):
    files = argv[1:]
    if not files:
        out = subprocess.run(["git", "ls-files", "*.json"], capture_output=True,
                             text=True, check=True).stdout
        files = [f for f in out.split("\n") if f]
    bad = 0
    for path in files:
        for problem in check(path):
            print("%s: %s" % (path, problem))
            bad += 1
    print("JSON files: %d, problems: %d" % (len(files), bad))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
