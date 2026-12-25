# Crafting choices in making order, with icons

Asked for by Block (2026-12-25): "the crafting choices should be visual and in order of when it can be made".
Branch `claude/project-thread-craft-order`, pull request 873.

## What the player sees

- E on a laid piece opens the pick list as before, but each row now starts with the icon of what it makes, drawn in the stock's own stone or metal (a flint hand axe from flint).
- The list runs in order of when each thing can be made: simple work from bare hands and found things first, work that needs made tools or parts later (a stick shows its rough digging stick and fire drill before its bow drill, drying rack and spindle).
- What can be made now still comes first and what is missing something still comes last, greyed; each of the two runs is in making order, under "Can make now" and "Missing something" on a long list.
- The highlighted row shows "Takes:" with an icon for each item it uses and how many are carried out of how many it needs, short ones in red.
- Holding a hammerstone over the ground, the crosshair now suggests the scratched stone map (the earliest of its crafts) instead of the rubbing stone.

## How it works

- `CraftOrder` (`scripts/gameplay/craft_order.gd`) works out every item's and recipe's making steps from bare hands once from the data: recipes (stock, stage uses, the earliest item for each tool action), process fields (drying, boiling, firing greenware, casting in a mould and the rest the progression check reads), and two short lists in `data/recipes.json` "choices": `casting_after` (a crucible for any cast) and `given_after` (the shaft furnace's copper and tin ingots wait for the furnace shaft).
- It is kept in `Engine` metadata and warmed behind the loading screen in `WorldStart` (about 30 to 45 ms once); nothing is refused by it, it only orders lists.
- `CraftChoices` sorts each run by step, then stage (improvised, basic, refined), then group and file order.
- `CraftPicker.icon_for` and `needs_for` give the icons and the "Takes:" strip.

## Tests

- Smoke shards 1, 3 and 4 locally on 251e44ab9: 0 failed (2619, 3092, 4961 passed); boot test done; shard 2 left to CI (its slow steps run past the container's limits), with its `smoke_craft_order` step run alone: 0 failed.

- New found step `smoke_craft_order`: every recipe reached, later work after what it needs (hand axe, hafted axe, crucible, cast axe head, bronze saw), both runs in making order, the two headings, icons on the rows, the "Takes:" strip on a stone knife.
- `smoke_craft_choices` now expects two or more headings instead of three or more.
- `tests/golden/target_hints.txt`: 8 lines rewritten, all the hammerstone suggestion above.

## Left

- Question 87301 (headings on a long list): built with the two run headings until Block or Kyle answer it.
