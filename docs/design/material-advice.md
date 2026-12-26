# Best materials for each tool part

First draft, asked for by Block on 2026-12-23 ("we need clearer indication of which material work best for which tools").
Helper: `MaterialAdvice` (`scripts/data/material_advice.gd`); test step `smoke_material_advice`.

## What a part can be made of

Every part of an item has a role that scores its material 0 to 100 (`Quality.suitability`, `data/materials.json` roles).
`MaterialAdvice.part_source(item, part)` traces which materials a part can really be:
- the item's own `material`, a part's `materials` list, or the item's `by_material` stones (the knapping stone);
- what the recipes that make it pass on from their stock (a recipe part's `from`: the stick's wood to the haft, the haft's wood to the axe, the cordage's fibre to the binding), and the greenware it is fired from;
- a recipe part that sets its own `material` (a rawhide thong, willow bast cord) gives only that material;
- raw stock no recipe makes keeps its own default material, except wood (sticks, poles and billets come from any tree) and the items in `MaterialAdvice.VARIES` (none now: the bank cobbles are knapping stones, whose `by_material` lists their stones, granite and limestone among them, as `GenPlacement.cobble_stone` lays them; keep the two in step);
- a recipe that lists `stones` passes on only those (a hammerstone is struck from a granite, basalt or quartzite knapping stone, and the knapped heads take only the stones that flake; Block, 2026-12-25).

`ranked(item, part)` scores those materials in the part's own condition (seasoned wood, sound stone, retted fibre), or a material of another category in its best condition, drops anything under `MIN_Q` (10), and sorts best first.
On a tool's edge part (its form's `edge_role`) each material also carries its edge life, the durability factor `ToolDefs.edge_mult` gives it (chert = 100%), and obsidian its faster cut.

## Where players see it

- **Field guide item pages:** "Best materials" lists every part of the item with a real choice (two or more materials that differ), for multi-part tools too (head, haft, binding), then the edge life, and for a one-part item below the refined stage the ceiling note: anything scoring the stage ceiling or more makes it equally good.
- **"Choosing materials" page** (Crafting chapter, `{auto:materials}`, `MaterialAdvice.guide_table`): every role a tool or ammunition part has, its materials best first, a few tools that use it, and edge life.
- **Made from (Block, question 2217):** tool details start with one compact line of their actual saved materials and part labels (for example, "Made from: flint head, oak haft, sinew binding").
  It does not list ammunition or stock, guess the origin of a cast metal, or add state to a stack.
- **Inventory details:** a tool or ammunition says how each of its parts' materials ranks ("Haft: birch, 6th of 8 woods (yew is best: 84 against 62)"); stock that feeds tools (a knapping stone, a stick, a fibre, cordage, bone) says where its material ranks for each kind of tool part it can become, with its edge life, and its score now when its condition is worse (green wood, fresh fibre).
- **Crosshair box** (Block, question 3131): looking at a tree (`TreeHints`) or at stock on the ground (`ItemHints`; a knapping stone, a hammerstone, a stick, a fibre, not a finished tool) adds one line: what its material is the best of its kind for (up to `SHORT_USES` uses, the ones most tools share first, named by `ROLE_USES`), or where it ranks for its best use ("Birch: 4th of 8 woods for digging sticks (yew is best)").
  Stock ranks only among materials of its own category (a knapping stone among stones).
- **Knapping and carving list:** the row detail for the picked piece says how good the stone or wood in front of you is for it ("This basalt: 60 for it, 6th of 6 stones (flint is best: 93)").

Rankings are cached in `Engine` metadata (`material_advice_cache`); the game data doesn't change while playing.
`MaterialAdvice.warm()` builds every ranking and every wood's crosshair line while the world loads (`WorldStart`, the guide stage), and the crosshair lines are cached per wood and per stone and material.
Before that, the first look at a tree or a stick built them all in one frame (60 to 120 ms here, 340 ms on the Low walk check's slow runner).

## Blades and chopping heads

Axe, adze and hand axe heads have their own role, `chopping_edge` (toughness 0.45, hardness 0.3, fracture 0.25; copper by hardness and toughness as for blades), so tough quartzite (72) and basalt (70) beat flint (67) and chert (65) there, while `cutting_edge` keeps flint (93) and chert (89) best for knives, flakes, scrapers, points and sickles (Block, question 3130).
A role's optional `wear` weighs the traits its edge wears by, against `wear_ref` (`ToolDefs.edge_mult`): a chopping head wears by edge retention and toughness evenly, measured so chert stays 100% (quartzite 126%, basalt 124%, flint 102%, obsidian 38%, copper 124%).
`ToolDefs.is_edge_role` says whether a role is either kind of edge (metal-edge recipes, stone looks), and `ToolDefs.edge_material` finds the head of an axe saved while its head was still a `cutting_edge` part.
Stacks made before keep the quality they were made with.
- Special uses by rule (Block, question 3445, 2026-12-24): a part role may list `"special"` points per material (`bow_limb` and `shaft` give ash 6 more), added in `Quality.suitability`; first-draft number.
