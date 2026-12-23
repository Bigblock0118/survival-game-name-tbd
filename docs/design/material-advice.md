# Best materials for each tool part

First draft, asked for by Block on 2026-12-23 ("we need clearer indication of which material work best for which tools").
Helper: `MaterialAdvice` (`scripts/data/material_advice.gd`); test step `smoke_material_advice`.

## What a part can be made of

Every part of an item has a role that scores its material 0 to 100 (`Quality.suitability`, `data/materials.json` roles).
`MaterialAdvice.part_source(item, part)` traces which materials a part can really be:
- the item's own `material`, a part's `materials` list, or the item's `by_material` stones (the knapping stone);
- what the recipes that make it pass on from their stock (a recipe part's `from`: the stick's wood to the haft, the haft's wood to the axe, the cordage's fibre to the binding), and the greenware it is fired from;
- a recipe part that sets its own `material` (a rawhide thong, willow bast cord) gives only that material;
- raw stock no recipe makes keeps its own default material, except wood (sticks, poles and billets come from any tree) and the items in `MaterialAdvice.VARIES` (a hammerstone is a granite, basalt, quartzite or limestone cobble, as `GenPlacement.cobble_stone` lays them; keep the two in step).

`ranked(item, part)` scores those materials in the part's own condition (seasoned wood, sound stone, retted fibre), or a material of another category in its best condition, drops anything under `MIN_Q` (10), and sorts best first.
On a tool's edge part (its form's `edge_role`) each material also carries its edge life, the durability factor `ToolDefs.edge_mult` gives it (chert = 100%), and obsidian its faster cut.

## Where players see it

- **Field guide item pages:** "Best materials" lists every part of the item with a real choice (two or more materials that differ), for multi-part tools too (head, haft, binding), then the edge life, and for a one-part item below the refined stage the ceiling note: anything scoring the stage ceiling or more makes it equally good.
- **"Choosing materials" page** (Crafting chapter, `{auto:materials}`, `MaterialAdvice.guide_table`): every role a tool or ammunition part has, its materials best first, a few tools that use it, and edge life.
- **Inventory details:** a tool or ammunition says how each of its parts' materials ranks ("Haft: birch, 6th of 8 woods (yew is best: 84 against 62)"); stock that feeds tools (a knapping stone, a stick, a fibre, cordage, bone) says where its material ranks for each kind of tool part it can become, with its edge life, and its score now when its condition is worse (green wood, fresh fibre).
- **Knapping and carving list:** the row detail for the picked piece says how good the stone or wood in front of you is for it ("This basalt: 60 for it, 6th of 6 stones (flint is best: 93)").

Rankings are cached in `Engine` metadata (`material_advice_cache`); the game data doesn't change while playing.

## Open

Questions 3030 (should axe and adze heads count toughness, as the guide's stone text says?) and 3031 (a line in the crosshair box) are in `docs/questions/q3030-material-advice.md`.
