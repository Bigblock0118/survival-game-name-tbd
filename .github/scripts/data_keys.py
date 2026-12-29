#!/usr/bin/env python3
"""Refuse a key used twice in one JSON object (question 2200, Block, 2026-12-22).

Godot's JSON reader keeps the last of two equal keys without a word, and the
data files key items, recipes and materials by id in one object. Two branches
that add the same id in different places both merge cleanly, and one entry
silently replaces the other; this check makes that a red CI run instead.

Reads every JSON file git tracks (data/*.json, assets/**/*.json and the rest)
and fails on a duplicate key or a file that doesn't parse.

It also reads the per-feature parts the game merges into the big files
(data/items/*.json, data/recipes/*.json, data/guide/*.json, data/textures/*.json; `DataParts`,
Block, 2026-12-24) and fails on an id that the big file and a part, or two
parts, both define: there the two keys are in different files, so the first
check can't see them. The game refuses them at startup too.

Usage: data_keys.py [FILE ...]   (run from the repository root; no files =
every tracked *.json)
"""
import json
import os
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


# Big file -> (folder of parts, the {id: ...} tables a part adds to).
PARTS = {
    "data/items.json": ("data/items", ["items"]),
    "data/recipes.json": ("data/recipes", ["recipes"]),
    "data/textures.json": ("data/textures", ["blocks", "entities", "models", "items", "wood_colours", "wood_looks"]),
    "data/guide.json": ("data/guide", ["sources", "search_words"]),
}


def _ids(data, tables, guide):
    """(table, id) pairs one file defines."""
    out = []
    if not isinstance(data, dict):
        return out
    for t in tables:
        table = data.get(t)
        if isinstance(table, dict):
            out += [(t, k) for k in table if not k.startswith("_")]
    if guide:
        for ch in data.get("chapters", []) if isinstance(data.get("chapters"), list) else []:
            if isinstance(ch, dict) and isinstance(ch.get("entries"), list):
                out += [("guide entry", e.get("id", "")) for e in ch["entries"] if isinstance(e, dict)]
    return out


def check_parts():
    """Ids defined in a big file and a part, or in two parts."""
    found = []
    for big, (folder, tables) in PARTS.items():
        paths = [big]
        if os.path.isdir(folder):
            paths += sorted(os.path.join(folder, n) for n in os.listdir(folder) if n.endswith(".json"))
        if len(paths) == 1:
            continue
        where = {}
        for path in paths:
            try:
                with open(path, encoding="utf-8") as f:
                    data = json.load(f)
            except (OSError, ValueError):
                continue   # reported by check()
            for key in _ids(data, tables, big == "data/guide.json"):
                if key in where:
                    found.append('%s: %s "%s" is defined twice (also in %s)' % (path, key[0], key[1], where[key]))
                else:
                    where[key] = path
    return found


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
    if not argv[1:]:
        for problem in check_parts():
            print(problem)
            bad += 1
    print("JSON files: %d, problems: %d" % (len(files), bad))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
