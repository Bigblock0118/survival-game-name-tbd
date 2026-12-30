#!/usr/bin/env python3
"""Progression check: items nothing gives and items nothing uses (a report; a gate with --against).

Run it from the repository root:

    python3 tools/progression/progression_check.py            # the short report
    python3 tools/progression/progression_check.py --all      # every item with its evidence
    python3 tools/progression/progression_check.py --json     # the same, for other tools
    python3 tools/progression/progression_check.py --category material part
    python3 tools/progression/progression_check.py --against origin/main   # exit 1 on a gap this branch adds

CI runs `--against` the base branch in the Smoke test's `changes` job (Block, 2026-12-28): it fails when an
item that was fine on the base has no giver (or only a guide sentence) or no use on the branch, a new item
included. Gaps already on the base never fail it. An item that is meant to have the gap for now goes in
`tools/progression/allowed_gaps.txt` with the reason.

It reads the game's data the way `GameData` does (the big files plus the per-feature parts in
`data/items/` and `data/guide/`) and looks for how each item can be got and what it is good for:

* GIVES (how the item comes into the world), strongest first:
  - a recipe output (`output`, `also`), a recipe's ruined-piece leftovers (`salvage`),
  - another item's process field naming it (`boils_into`, `dries_into`, `crushes_into`, ...),
  - a block that yields or drops it (`data/blocks.json`), or `starting` on its own item,
  - a gives-like place in a data file (a plant's `gives`, an animal's drops, a band's goods ...),
  - only named somewhere else: any other mention in a data file, or a quoted id in `scripts/`,
  - only a line under the guide's `sources` (prose that nothing in the game's data or code backs up).
* USES (what the item is good for):
  - a recipe input, extra, part or stage material, or a recipe's `salvage` input,
  - a process field of its own (it boils, dries, grinds, casts ... into something),
  - another item's field that names it (a default part, a lamp's fuel, a container's accepted item ...),
  - a mention in another data file or a quoted id in `scripts/`.
  - Foods, tools, clothing, containers, ammunition and waste are used by being eaten, held, worn or filled,
    so they only show here with `--terminal`.

It is a static read: it can't see an id that code builds from pieces (`species + "_pelt"`), and a quoted id in
a script only means the id is named there, not that it is given or used. So the lists are places to look at,
not proof: an item in "named only in code or data" has a giver somewhere, and the lists say where to read.
Only items with no trace at all, or only a guide sentence, are likely gaps, and only `--against` fails.
"""

import argparse
import glob
import io
import json
import os
import re
import subprocess
import sys
import tarfile
import tempfile
from collections import defaultdict

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))

# Data files that list or name every item for other reasons, so a mention there says nothing.
SKIP_DATA = {"items", "recipes", "guide", "textures", "blocks", "motion_pack", "motions",
             "ground_spots", "sound", "far_art", "materials", "lighting", "climate", "ingredient_groups"}

# Item categories that are used just by being eaten, held, worn, filled or thrown away.
TERMINAL = {"food", "tool", "clothing", "container", "ammo", "waste"}

# Item fields that give a use by themselves: the item is set down, laid, worn, drunk, painted with and so on.
USE_FIELDS = {"places_shape", "places_cell", "bedding", "bedding_c", "remedy", "wear", "container", "light",
              "vessel", "paint", "water_paint", "sow", "live", "food", "clothing", "tool", "poison", "bed_rest",
              "tamp", "dry_stone", "pot_lid", "form", "sting_guard", "carries_w", "bowl", "finish", "beehive",
              "roof_cover", "holds_water_l", "mould", "fireproof", "ladder"}

# An item field whose value is something made from the owner: the owner is processed, the target is given.
PROCESS_FIELDS = {
    "boils_into", "dries_into", "cooks_into", "grinds_into", "smokes_into", "bakes_into",
    "leaches_into", "eat_leaves", "spoil/rots_into", "spoil/ripens_into", "greenware", "crushes_into",
    "breaks_leave", "strains_into", "rubs_into", "draws_into", "threshes_into", "winnows_into",
    "saws_into", "stand_dry", "mould/casts", "water_paint/makes", "tool/split",
}

# Words in a data path that mean "this is what you get".
GIVE_WORDS = {"gives", "drops", "drop", "loot", "yield", "yields", "goods", "finds", "leaves", "produces", "starting"}

# Recipe keys that hold text or settings, not items.
RECIPE_SKIP = {"name", "verb", "refuse", "bonus", "tool", "kind", "blank", "surfaces", "skill", "pattern",
               "weave", "coil", "twist", "state", "max_mistakes", "flaws", "form", "edge", "flag", "metals",
               "seconds", "hits", "count", "optional", "work", "fire", "glue", "seal", "quality_loss",
               "tool_bonus", "dry_wood"}

QUOTED = re.compile(r'"([a-z][a-z0-9_]*)"')

ALLOWED = os.path.join(os.path.dirname(os.path.abspath(__file__)), "allowed_gaps.txt")


def load(path):
    with open(os.path.join(ROOT, path), encoding="utf-8") as f:
        return json.load(f)


def part_files(folder):
    return sorted(glob.glob(os.path.join(ROOT, "data", folder, "*.json")))


def load_items():
    items = dict(load("data/items.json")["items"])
    for path in part_files("items"):
        with open(path, encoding="utf-8") as f:
            for k, v in json.load(f).get("items", {}).items():
                if not k.startswith("_"):
                    items[k] = v
    return {k: v for k, v in items.items() if not k.startswith("_")}


def load_recipes():
    recipes = dict(load("data/recipes.json")["recipes"])
    for path in part_files("recipes"):
        with open(path, encoding="utf-8") as f:
            recipes.update(json.load(f).get("recipes", {}))
    if os.path.exists(os.path.join(ROOT, "data/ingredient_groups.json")):   # an older ref has none
        expand_groups(recipes, load("data/ingredient_groups.json").get("groups", {}))
    return recipes


def expand_groups(recipes, groups):
    """Write each "any_of" step out as GameData does (scripts/data/ingredient_groups.gd)."""
    for recipe in recipes.values():
        for stage in recipe.get("stages", []):
            if "any_of" not in stage:
                continue
            (name, n), = stage.pop("any_of").items()
            first, *rest = groups[name]
            stage["uses"] = {first["item"]: n}
            stage["alt"] = [dict({k: v for k, v in c.items() if k != "item"}, uses={c["item"]: n}) for c in rest]


def load_guide():
    guide = load("data/guide.json")
    sources = dict(guide.get("sources", {}))
    chapters = list(guide.get("chapters", []))
    for path in part_files("guide"):
        with open(path, encoding="utf-8") as f:
            part = json.load(f)
        sources.update({k: v for k, v in part.get("sources", {}).items() if not k.startswith("_")})
        chapters.extend(part.get("chapters", []))
    text = []
    for ch in chapters:
        for en in ch.get("entries", []):
            text.extend(str(t) for t in en.get("text", []))
    return sources, text


def walk(node, path, visit, skip=()):
    """Call visit(kind, value, path) for every dict key ('key') and string value ('val') below node."""
    if isinstance(node, dict):
        for k, v in node.items():
            if k.startswith("_") or k in skip:
                continue
            visit("key", k, path)
            walk(v, path + [k], visit, skip)
    elif isinstance(node, list):
        for v in node:
            walk(v, path, visit, skip)
    elif isinstance(node, str):
        visit("val", node, path)


def analyse():
    items = load_items()
    ids = set(items)
    recipes_file = load("data/recipes.json")
    recipes = load_recipes()
    sources, guide_text = load_guide()

    ev = {i: defaultdict(list) for i in ids}  # item -> evidence kind -> list of short notes

    def add(i, kind, note):
        if i in ev and note not in ev[i][kind]:
            ev[i][kind].append(note)

    # Recipes: outputs and also are gives, everything else named is a use.
    for rid, r in recipes.items():
        add(r.get("output"), "recipe_gives", rid)
        for k in (r.get("also") or {}):
            add(k, "recipe_gives", rid)

        def recipe_use(kind, value, path, rid=rid):
            if value in ids and value != recipes[rid].get("output"):
                add(value, "recipe_uses", rid)
        walk({k: v for k, v in r.items() if k not in ("output", "also")}, [], recipe_use, RECIPE_SKIP)
    for src, d in recipes_file.get("salvage", {}).items():
        add(src, "recipe_uses", "salvage")
        for k in ("flake", "core"):
            add(d.get(k), "recipe_gives", "salvage of " + src)

    # Items: their own fields name other items.
    for owner, d in items.items():
        if "starting" in d:
            add(owner, "block_gives", "starting kit")

        def item_ref(kind, value, path, owner=owner):
            if value not in ids or value == owner or not path:
                return
            top = path[0]
            joined = "/".join(path[:2]) if len(path) > 1 else top
            if top in PROCESS_FIELDS or joined in PROCESS_FIELDS:
                add(value, "process_gives", "%s (%s)" % (owner, joined))
                add(owner, "process_uses", joined)
            else:
                add(value, "related_uses", "%s (%s)" % (owner, joined))
        for field, value in d.items():
            if field.startswith("_"):
                continue
            walk({field: value}, [], lambda kind, v, p: item_ref(kind, v, p), ())

    # Blocks that yield or drop an item.
    for b in load("data/blocks.json").get("blocks", []):
        for k in ("yields", "drops"):
            add(b.get(k), "block_gives", "block %s" % b.get("name"))

    # Other data files naming items.
    for path in sorted(glob.glob(os.path.join(ROOT, "data", "*.json"))):
        name = os.path.basename(path)[:-5]
        if name in SKIP_DATA:
            continue
        with open(path, encoding="utf-8") as f:
            data = json.load(f)

        def data_ref(kind, value, p, name=name):
            if value in ids:
                where = "%s:%s" % (name, "/".join(p[:3]))
                give = bool(GIVE_WORDS & set(p))
                add(value, "data_gives" if give else "data_named", where)
        walk(data, [], data_ref)

    # Quoted ids in the game's scripts.
    for path in sorted(glob.glob(os.path.join(ROOT, "scripts", "**", "*.gd"), recursive=True)):
        rel = os.path.relpath(path, ROOT)
        with open(path, encoding="utf-8") as f:
            for line in f:
                if line.lstrip().startswith("#"):
                    continue
                for m in QUOTED.finditer(line):
                    if m.group(1) in ids:
                        add(m.group(1), "code_named", rel)

    # The guide: sources and {item:...} mentions in the text.
    for i in sources:
        add(i, "guide_source", "sources")
    token = re.compile(r"\{item:([a-z0-9_]+)")
    for t in guide_text:
        for m in token.finditer(t):
            add(m.group(1), "guide_mentions", "text")

    rows = {}
    for i in sorted(ids):
        e = ev[i]
        cat = items[i].get("category", "")
        if e["recipe_gives"] or e["process_gives"] or e["block_gives"] or e["data_gives"]:
            gives = "made"
        elif e["data_named"]:
            gives = "named in data"
        elif e["code_named"]:
            gives = "named in code only"
        elif e["guide_source"]:
            gives = "guide text only"
        else:
            gives = "nothing"
        if e["recipe_uses"] or e["process_uses"] or e["related_uses"]:
            uses = "used"
        elif e["data_named"] or e["code_named"]:
            uses = "named"
        elif cat in TERMINAL or USE_FIELDS & set(items[i]):
            uses = "end use"
        else:
            uses = "nothing"
        rows[i] = {"name": items[i].get("name", i), "category": cat, "gives": gives, "uses": uses,
                   "evidence": {k: v for k, v in e.items() if v}}
    return rows


def short(i, row, show_ev=False):
    line = "  %-34s %-10s %s" % (i, row["category"], row["name"])
    if show_ev:
        ev = row["evidence"]
        bits = []
        for k in ("recipe_gives", "process_gives", "block_gives", "data_gives", "data_named", "code_named",
                  "recipe_uses", "process_uses", "related_uses", "guide_source", "guide_mentions"):
            if k in ev:
                bits.append("%s=%d" % (k, len(ev[k])))
        line += "\n      " + ", ".join(bits)
    return line


def gaps(rows):
    """{(item, what is missing)} for the items that count as gaps."""
    out = set()
    for i, r in rows.items():
        if r["gives"] in ("nothing", "guide text only"):
            out.add((i, "nothing gives it"))
        if r["uses"] == "nothing":
            out.add((i, "nothing uses it"))
    return out


def analyse_ref(ref):
    """analyse() on the data and scripts of another commit."""
    global ROOT
    here = ROOT
    tar = subprocess.run(["git", "-C", here, "archive", ref, "data", "scripts"],
                         check=True, stdout=subprocess.PIPE).stdout
    with tempfile.TemporaryDirectory() as d:
        with tarfile.open(fileobj=io.BytesIO(tar)) as t:
            if hasattr(tarfile, "data_filter"):
                t.extractall(d, filter="data")
            else:
                t.extractall(d)
        ROOT = d
        try:
            return analyse()
        finally:
            ROOT = here


def allowed_ids():
    if not os.path.exists(ALLOWED):
        return set()
    with open(ALLOWED, encoding="utf-8") as f:
        return {line.split()[0] for line in f if line.strip() and not line.lstrip().startswith("#")}


def against(ref):
    rows = analyse()
    allowed = allowed_ids()
    new = sorted(g for g in gaps(rows) - gaps(analyse_ref(ref)) if g[0] not in allowed)
    if not new:
        print("Progression check against %s: no new gap in %d items" % (ref, len(rows)))
        return 0
    print("Progression check against %s: this change adds %d gap(s)" % (ref, len(new)))
    for i, what in new:
        print("  %-34s %-10s %s: %s" % (i, rows[i]["category"], rows[i]["name"], what))
    print("Give each a recipe, a source or a use. One that is meant to wait goes in "
          "tools/progression/allowed_gaps.txt with the reason.")
    return 1


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--all", action="store_true", help="list every item with its evidence counts")
    ap.add_argument("--json", action="store_true", help="print the whole table as JSON")
    ap.add_argument("--category", nargs="*", help="only these item categories")
    ap.add_argument("--terminal", action="store_true", help="also list foods, tools, clothing, containers, ammo and waste nothing uses")
    ap.add_argument("--named", action="store_true", help="also list items given or used only by being named in data or code")
    ap.add_argument("--evidence", metavar="ITEM", help="print every place one item is named")
    ap.add_argument("--against", metavar="REF", help="fail on a gap that isn't there at commit REF")
    args = ap.parse_args()
    if args.against:
        sys.exit(against(args.against))

    rows = analyse()
    if args.evidence:
        row = rows.get(args.evidence)
        if row is None:
            sys.exit("unknown item: %s" % args.evidence)
        print(json.dumps(row, indent=2, ensure_ascii=False))
        return
    if args.category:
        rows = {k: v for k, v in rows.items() if v["category"] in args.category}
    if args.json:
        print(json.dumps(rows, indent=1, ensure_ascii=False))
        return

    def pick(field, value):
        return [(i, r) for i, r in rows.items() if r[field] == value]

    nothing_gives = pick("gives", "nothing")
    guide_only = pick("gives", "guide text only")
    nothing_uses = pick("uses", "nothing")
    end_use = pick("uses", "end use")
    code_only = pick("gives", "named in code only")
    named_gives = pick("gives", "named in data")
    named_uses = pick("uses", "named")

    print("Progression check: %d items" % len(rows))
    print("  given by a recipe, process, block or data entry: %d" % sum(1 for r in rows.values() if r["gives"] == "made"))
    print("  given only where a data file names it (no recipe or block): %d" % len(named_gives))
    print("  given only where the scripts name it: %d" % len(code_only))
    print("  given only by a guide sentence: %d" % len(guide_only))
    print("  given by nothing at all: %d" % len(nothing_gives))
    print("  used by a recipe, process or other item: %d" % sum(1 for r in rows.values() if r["uses"] == "used"))
    print("  used only where data or code names it: %d" % len(named_uses))
    print("  used by being eaten, held, worn or filled: %d" % len(end_use))
    print("  used by nothing: %d" % len(nothing_uses))
    print("Static read: ids built in code from pieces aren't seen, and a mention isn't proof. See the file's docstring.")

    def section(title, pairs, ev=False):
        print("\n%s (%d)" % (title, len(pairs)))
        for i, r in pairs:
            print(short(i, r, ev))
        if not pairs:
            print("  none")

    section("Nothing gives these: no recipe, process, block or data entry names them, and nothing in the scripts either", nothing_gives)
    section("Only the scripts name these as given (no recipe, block or data file): read the code to confirm", code_only, True)
    section("Only a guide sentence says how to get these (check the game really gives them)", guide_only)
    section("Nothing uses these (not a recipe input, not processed, not named anywhere, not a food, tool, garment or container)", nothing_uses)
    if args.terminal:
        section("Eaten, held, worn or filled, but no recipe or process uses them", end_use)
    if args.named:
        section("Given only where a data file names them (read there to confirm)", named_gives, True)
        section("Used only where data or code names them (read there to confirm)", named_uses, True)
    if args.all:
        section("Every item", list(rows.items()), True)
    if not (args.terminal or args.named or args.all):
        print("\nMore: --terminal, --named, --all, --evidence ITEM, --json, --category CAT ...")


if __name__ == "__main__":
    main()
