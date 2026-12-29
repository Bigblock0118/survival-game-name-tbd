#!/usr/bin/env python3
"""Test gaps: the recipes, items, animals, plants and request actions no test names (a report, not a gate).

Run it from the repository root:

    python3 tools/progression/test_gaps.py                 # the short report
    python3 tools/progression/test_gaps.py --group recipes # one group: requests, recipes, items, animals, plants
    python3 tools/progression/test_gaps.py --where ITEM    # the test files that name an id
    python3 tools/progression/test_gaps.py --json          # the same, for other tools

It lists every id of each group, reads every `.gd` file under `tests/`, and reports the ids that appear in none
of them as a whole word (in code, a string or a comment). For a request action it looks for the function's
name, `request_craft`, and for the others the id as the data files spell it, `gorge_line_twine`.

Read the lists as places to look, not as proof, the way `progression_check.py` is read:

* An id that IS named may still not be tested: a test can name an item only to put it in the inventory.
* An id that is NOT named may still be run: some tests walk every item or every recipe
  (`smoke_no_free_items.gd` sets down every placeable item, the icon check reads every item), and a test can
  build an id from pieces (`species + "_pelt"`). What those loops don't do is use the thing the way a player
  does, so a recipe listed here has most likely never been crafted by a test from start to finish.
* A recipe's line also says whether the item it makes is named, which is the weaker kind of cover.

Nothing here fails the build. A branch that adds a recipe, an item, an animal or a plant runs it before and
after: what the branch added should not show up in the second run, or its pull request says why it does.
"""

import argparse
import glob
import json
import os
import re
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
GROUPS = ["requests", "recipes", "items", "animals", "plants"]
WORD = re.compile(r"[A-Za-z0-9_]+")
REQUEST = re.compile(r"^\s*(?:static\s+)?func\s+(request_[A-Za-z0-9_]+)\s*\(", re.M)


def load(path):
    with open(os.path.join(ROOT, path), encoding="utf-8") as f:
        return json.load(f)


def keys(table):
    return {k: v for k, v in table.items() if not k.startswith("_")}


def load_items():
    """The big file plus the per-feature parts in data/items/, as GameData merges them."""
    items = keys(load("data/items.json")["items"])
    for path in sorted(glob.glob(os.path.join(ROOT, "data", "items", "*.json"))):
        with open(path, encoding="utf-8") as f:
            items.update(keys(json.load(f).get("items", {})))
    return items


def load_recipes():
    """data/recipes.json plus the files in data/recipes/, as GameData merges them."""
    recipes = keys(load("data/recipes.json")["recipes"])
    for path in sorted(glob.glob(os.path.join(ROOT, "data", "recipes", "*.json"))):
        with open(path, encoding="utf-8") as f:
            recipes.update(keys(json.load(f).get("recipes", {})))
    return recipes


def request_actions():
    """Every `func request_*` under scripts/, with the files that define it."""
    found = {}
    for path in sorted(glob.glob(os.path.join(ROOT, "scripts", "**", "*.gd"), recursive=True)):
        with open(path, encoding="utf-8") as f:
            for name in REQUEST.findall(f.read()):
                found.setdefault(name, []).append(os.path.relpath(path, ROOT).replace(os.sep, "/"))
    return found


def test_words():
    """Each word in the test files, with the files it is in."""
    words = {}
    files = sorted(glob.glob(os.path.join(ROOT, "tests", "**", "*.gd"), recursive=True))
    for path in files:
        rel = os.path.relpath(path, ROOT).replace(os.sep, "/")
        with open(path, encoding="utf-8") as f:
            for word in set(WORD.findall(f.read())):
                words.setdefault(word, []).append(rel)
    return words, len(files)


def analyse():
    words, test_files = test_words()
    recipes = load_recipes()
    items = load_items()
    notes = {
        "requests": {k: "defined in " + ", ".join(v) for k, v in request_actions().items()},
        "recipes": {},
        "items": {k: str(v.get("category", "?")) if isinstance(v, dict) else "?" for k, v in items.items()},
        "animals": {k: "" for k in keys(load("data/animals.json")["species"])},
        "plants": {k: "" for k in keys(load("data/plants.json")["species"])},
    }
    for rid, rec in recipes.items():
        out = str(rec.get("output", "?"))
        cover = "named" if out in words else "not named either"
        notes["recipes"][rid] = f"{rec.get('kind', '?')}, makes {out} ({cover})"
    groups = {}
    for group in GROUPS:
        ids = notes[group]
        missing = sorted(i for i in ids if i not in words)
        groups[group] = {"total": len(ids), "unnamed": {i: ids[i] for i in missing}}
    return {"test_files": test_files, "groups": groups}, words


def main():
    ap = argparse.ArgumentParser(description="List what no test file names. A report: it never fails.")
    ap.add_argument("--group", choices=GROUPS, action="append", help="show only this group (may be repeated)")
    ap.add_argument("--where", metavar="ID", help="list the test files that name ID")
    ap.add_argument("--json", action="store_true", help="print the report as JSON")
    args = ap.parse_args()
    report, words = analyse()
    if args.where:
        files = sorted(words.get(args.where, []))
        print(f"{args.where}: named in {len(files)} test file(s)")
        for f in files:
            print("  " + f)
        return 0
    shown = args.group or GROUPS
    if args.json:
        out = {"test_files": report["test_files"], "groups": {g: report["groups"][g] for g in shown}}
        json.dump(out, sys.stdout, indent=1, sort_keys=True)
        print()
        return 0
    print(f"Test gaps: ids that none of the {report['test_files']} test files names (a place to look, not proof)")
    for group in shown:
        row = report["groups"][group]
        print(f"\n{group}: {len(row['unnamed'])} of {row['total']} not named in any test")
        for i, note in row["unnamed"].items():
            print(f"  {i}" + (f"  [{note}]" if note else ""))
    return 0


if __name__ == "__main__":
    sys.exit(main())
