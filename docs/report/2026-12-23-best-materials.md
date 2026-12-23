# Best materials for each tool (2026-12-23)

Asked for by Block (2026-12-23): "we need clearer indication of which material work best for which tools".

- Before: only one-part items' field guide pages had a "Best materials" line, and a stage ceiling often hid it (a stone hand axe tops out at 70, so the line said nothing).
  A tool's head, haft and binding were never ranked, and nothing said what a stone or stick in hand was good for.
- **`MaterialAdvice`** (`scripts/data/material_advice.gd`) ranks the materials every part can really be made of, traced through how the item is made, with edge life on edge parts.
  Design: `docs/design/material-advice.md`.
- **Field guide item pages:** "Best materials" now lists every part (for a hafted stone axe: Head flint 93 · chert 89 · obsidian 80 · quartzite 71 · vein quartz 62 · basalt 60, then the haft's woods and the binding's fibres), how long each stone's edge lasts against chert, and, for a basic or improvised tool, that anything scoring the ceiling or more makes it equally good.
- **New "Choosing materials" page** (Crafting chapter): what each kind of part wants, where to see the rankings, and a table of every part role used by tools with its materials best first.
- **Inventory details:** a tool says how its parts' materials rank and which would be best ("Haft: birch, 6th of 8 woods (yew is best: 84 against 62)"); a knapping stone, stick, fibre, cordage or bone says where it ranks for each kind of tool part, its edge life, and its score now if it is green or fresh.
- **Knapping and carving list:** the picked row says how good the stone or wood in front of you is for that piece.
- The old `GuideBook._best_materials` and `_possible_materials` moved into the helper and now trace multi-part tools and the knapping stone's `by_material` stones.
- Found while building it: the guide's "Knapping stones" text says quartzite and basalt make the best axes, but the scores put them below flint and chert for every edge (question 3030, asked on a card).
- No save, data or generation change.
- Tested: new step `smoke_material_advice` (rankings match `Quality`, edge life matches the tool's durability factor, possible materials for heads, hafts, bindings, copper heads and hammerstones, the guide pages and table, the inventory lines and the knapping list), and `smoke_copper_polish` still passes.
