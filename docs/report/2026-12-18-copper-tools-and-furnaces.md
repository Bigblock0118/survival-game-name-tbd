# Copper pick, adze, tongs and furnaces (2026-12-18)

Asked for by Block: the rest of his copper tool order (step 3) and the furnaces, built on branch `claude/project-thread-al5pth` after PR 239.

Built:

- Stone and clay moulds for a pick head, an adze blade and tong jaws, each one 0.5 kg lot (question 631).
- The copper pick (breaks rock up to chert, faster than the antler pick), the copper adze (hews faster than the ground stone adze) and copper-jawed tongs; the pick and adze are re-edged by annealing and hammering.
- Pouring needs tongs carried in the inventory (Block, question 657): wooden tongs char fast, copper-jawed tongs hardly wear.
- The bowl furnace (`Furnace`): a fired fireclay lining in a fire pit runs a crucible hotter and quicker on slower charcoal; a fireclay tuyere makes the bellows far stronger (Block, question 690).
- The shaft furnace (`ShaftFurnace`): a fireclay shaft on a bowl furnace with a tuyere takes ore straight in, smelts only with the bellows, and gives copper cakes, one lot each, that melt down in a crucible (Block, question 690).
- Annealing is its own action (Block, question 654): right-click a copper piece or tool onto a burning fire; recipes lost their annealing steps, and the small blade takes fewer blows so it comes out work-hardened.
- Worn furnace linings and shafts are mended with a lump of fireclay (Block, question 692).
- Voxel icons and models for every new item, the crucible, lining, tuyere and shaft drawn in the fire, and a field guide page "furnaces" with a picture; the smelting page mentions tongs and the heavier tools.

How it works: see `docs/design/copper-working.md`.
No save version change: new keys on fire entities and stacks.

Tested: `tests/smoke_copper_tools.gd` (step `smoke_copper_tools`) and the updated `tests/smoke_smelting.gd` and `tests/smoke_cold_work.gd`, the full smoke test and the boot test.

Block also answered questions 655 (charcoal from the fire around the crucible, as built), 656 (a bead necklace later), 658 (no slag) and 691 (pick head one lot, as built).

Left: the bead necklace (question 656, with the equipment depth work).
