# Progression check script (2026-12-24)

Asked for by Block (the project review's "implement what we can now", row 26).
Owner: Block.

`tools/progression/progression_check.py` reports items nothing gives and items nothing uses.
It is a report only: it exits 0 and is not part of CI.
How to run it is in "Workflow" in `CLAUDE.md`.

## What it reads

- `data/items.json` plus every `data/items/*.json`, and `data/guide.json` plus every `data/guide/*.json`.
- `data/recipes.json`: each recipe's `output` and `also` give an item, everything else a recipe names is a use, and `salvage` leaves flakes and cores from its input.
- Items' own fields: process fields such as `boils_into`, `dries_into`, `crushes_into` and `breaks_leave` give the target and use the owner; other fields that name an item (a default part, a lamp's fuel) use it.
- `data/blocks.json` `yields` and `drops`, and an item's `starting` kit.
- The other `data/*.json` files (plants, animals, trade, fire, metal and so on): a mention under a path like `gives`, `drops` or `goods` counts as a giver, any other mention as "named".
- Quoted ids in `scripts/**/*.gd`.
- The guide's `sources` and `{item:...}` links.

## Result on main at a62edbecc (638 items)

- 594 items are made by a recipe, a process field, a block or a data entry that says "gives".
- 36 are given only where a data file names them, and 8 only where the scripts name them (`brood_comb`, `dugout_canoe`, `dugout_trough`, `elm_bast`, `horse_hoof_fungus`, `linden_bast`, `propolis`, `smouldering_amadou`).
  Each has its guide `sources` line, as the game's own check requires.
- No item is given by nothing at all, and none has only a guide sentence behind it.
- Nothing is left that no recipe, process, field or mention uses, once items used by being eaten, held, worn, set down or filled are counted.
  84 of them are used only that way (`--terminal` lists them): cooked and boiled foods, bedding, hives, bowls and the like.

## Limits

It is a static read.
An id that code builds from pieces (`species + "_pelt"`) isn't seen, and a quoted id in a script only means the id is named there.
Item fields that mean "set down" or "worn" are a list in the script (`USE_FIELDS`); a new kind of use needs adding there, or its items show under "Nothing uses".
