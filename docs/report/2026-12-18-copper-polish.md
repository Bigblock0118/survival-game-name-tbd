# Copper path polish (2026-12-18)

Asked for by Block (2026-12-18), on branch `claude/project-thread-h1iv2b`: the small leftovers from the copper path check (`docs/report/2026-12-18-copper-path-check.md`).

Built:
- Crushed ore, picked ore and fireclay lay on the ground as a plain cone and two plain rocks.
  They now have voxel icons and ground models in the style of Block's sheets (art generator `copper_ground_voxel.py`, exported through `export_voxel_items.py` into `assets/models/voxel_items.json`, drawn by `VoxelItems`): crushed ore is a low heap of grey grit with green grains, picked ore three green lumps, fireclay a grey-buff lump with red-brown grog specks.
- Uses out in the world now show as a "Leads to:" line on the field guide's item pages and in the inventory details, and in the craft panel's "Leads to" (new helper `WorldUses`, read from the game data): smelting charge, washing crushed ore, crucibles, moulds and their casts, bellows, furnace lining, tuyere and shaft, pit-firing greenware, grinding in a mortar, and charcoal as smelting fuel.
- Copper tongs say what they do ("lifts a hot crucible to pour it").
- "Best materials" on an item page lists only materials the item can really be: ones its default condition applies to (so a cast copper head no longer lists chert first), scoring at least 10 (no soil or sand for a clay body), and those its sources give, traced through recipe stock, greenware and a part's new optional `materials` list (the sandstone slab is always sandstone, so stone moulds list none).
- Fixed: `docs/roadmap/m8-copper-bridge.md` on main still had merge conflict markers; both sides are kept, without the stale "Next" line.

Tested: new smoke step `smoke_copper_polish` (`tests/smoke_copper_polish.gd`), with `smoke_copper_path`, `test_guide` and `smoke_item_uses` (`--only`); the full smoke and boot test before the push.
