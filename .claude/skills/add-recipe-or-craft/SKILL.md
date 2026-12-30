---
name: add-recipe-or-craft
description: Add or change a recipe or a way of crafting something, with every list, hand and guide page that reads it. Use when a branch adds a recipe, a crafting stage, a workpiece kind, a tool action, a hand move or a right-click use.
---

# Add a recipe or a craft

The rules are "Engine and code" in `CLAUDE.md`; the designs are `docs/design/crafting.md` and `docs/design/hand-moves.md`.
A new item in the recipe also walks skill `add-item`.

## The data

- Recipes are in `data/recipes/`, a file for each goal of the pick list, `{"recipes": {...}}`; a new feature's go in a file of its own there, and `data/recipes.json` keeps only what all recipes share.
  Each has `name`, `input`, `output`, `kind` (pattern, steps, repair, weave or coil), `tool`, `surfaces`, `parts`, and either `stages` or `seconds`; `GameData._validate_recipe` says the rest.
- A step that offers a usual set of choices (glue, binding, fat, sweetener, stuffing) writes `"any_of": {"glue": 1}` instead of `uses` and `alt` (`data/ingredient_groups.json`, `docs/design/ingredient-groups.md`).
- A new kind goes in `GameData.RECIPE_KINDS`, a new workpiece tool in `CRAFT_TOOLS`, a new tool action in `TOOL_ACTIONS`, each with the code that handles it.
- A group for the pick list's goal tiles is `data/recipes.json` "choices".
- A recipe that takes a tool in the hand as its input changes what the box under the crosshair says: check `smoke_target_hints`.

## Who reads it

Most of these read the data by themselves, so check each rather than add to it.

| What | Where (`scripts/`) | Check |
|---|---|---|
| Rules of a strike or stage | `gameplay/crafting.gd` | a new kind of work is here, not in the authority |
| What it needs: stock, parts, tools, a fire | `gameplay/recipe_requirements.gd` | the list, the strike and the two hands give the same reason |
| Laying stock and working it | `gameplay/workpieces.gd` (`gameplay/weaving.gd` for weaves) | it lays on each of its `surfaces` |
| Both hands, hold R | `gameplay/hand_assembly.gd`, `gameplay/craft_why.gd` | the two hands find it, or say what is missing |
| Worked place by place | `gameplay/hand_moves.gd`, `data/hand_moves.json`, `data/hand_moves/` | a steps recipe listed there has a look for each stage |
| Pick list and its order | `gameplay/craft_choices.gd`, `gameplay/craft_order.gd`, `ui/craft_picker.gd`, `ui/craft_in_world.gd` | it shows in its group, in making order, with an icon and what it takes |
| What makes and uses what | `data/data_lookups.gd`, `data/item_uses.gd` | the item's guide page and inventory details name it |
| Tech tree and unlock line | `gameplay/tech_tree.gd`, `gameplay/tech_graph.gd`, `ui/unlock_notes.gd` | it can be reached; a made-by-process item follows its source |
| Right click with an item | `gameplay/rmb_table.gd` | a new use is an `rmb_...` row in its system's file and one line in the table, in the right place in the order (`docs/design/right-click-table.md`) |

## With it

- A field guide page or update, and a tip and crosshair line for the craft (skill `add-item`, "Guide" and "Tips and hints").
- A new `request_*`, saved state or stack key: read `.claude/rules/state-and-saves.md`.

## Check

```
python3 .github/scripts/data_keys.py
python3 tools/progression/progression_check.py
python3 tools/progression/test_gaps.py
godot --headless --path . -s res://tests/smoke_test.gd -- --only=test_m2_crafting,smoke_craft_order,smoke_craft_choices,smoke_hand_moves,smoke_tech_tree,smoke_tech_graph,smoke_guide,smoke_target_hints,smoke_first_tips,smoke_no_free_items
```

A new recipe is made once in a smoke check, so `test_gaps.py` doesn't list it.
Then skill `run-tests` for the rest.
