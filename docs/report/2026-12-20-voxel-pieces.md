# Voxel placed pieces and warm chert (2026-12-20)

Asked for by Block (2026-12-20): build his answers to questions 961 (rebuild the placed pieces still built from round parts in the voxel style, a group at a time with previews first) and 962 (warm the voxel tools' chert to the game's chert red).
Branch `claude/project-thread-0gwfsh`.
Previews: `voxel-pieces/` in the project files (`chert_icons_v1`, `traps_v1`, `sap_taps_v1`, `racks_loom_v1`, `haulers_v1`, `fire_parts_v1`, `stores_v1`), each shown to Block before its group went in.

## What the player sees

- **Chert (question 962).** The flake, scraper, hand axe, knife blade, hafted axe head and the spear, arrow and dart points are warm grey like chert elsewhere, in the hand, on the ground and in their icons.
  Block chose the full `CHERT_RED` tint over a half-strength one.
- **Traps.** Snare, gorge line, fish trap, fishing net, pit cover, box trap and deadfall are built from cubes in the colours of the trap items' own voxel models, in every state: set, baited, sprung, shut and with a catch.
  A deadfall weighted by a felled log draws the log in cubes too.
- **Sap taps.** The spout, the cord, the container hung under it with the sap rising a row of cubes at a time, and the healed scars.
- **Racks and the loom.** The poles, pegs, caps and lashings; what hangs on them, the warp and the loom weights are as before.
  Arrow and dart shafts standing on the tool rack are square.
- **Haulers.** The sledge's cord traces, the bundle on a travois, the covered load on a sledge and a lashed log with its cord bands.
- **Fires.** The stick teepee (charred once burning, collapsed as embers), the tinder nest, digging sticks hardening, stones heating (glowing when hot), the coal heap and the grass packed round pots in a firing; the ring, ash and flames are Block's voxel fire pack as before.
- **Stores and work pieces.** Placed bark baskets and cloth sacks stand as their voxel item models; food bundles in a storage pit, the drying rack's poles (and its cord when hung from a beam), the mortar with its meal, the compost bin with its heap rising and darkening, and the hide liner in a boiling pit with its water.

## How it works

- `VoxelShapes` (new): fills boxes, turned boxes, rods, rings, tubes (solid or a shell, open at either end) and balls into a grid of cubes, each cell its own colour (a colour, a list picked per cell, or a function of the cell for weave and plank seams), and makes one mesh through `VoxelItems.grid_mesh` (split out of `_cells_mesh`).
  Colours are written as in the icons and toned like the voxel ground items (dimmed by `SEEN`, passed so the shader gets them as the box items' colours).
  A thin rod is a line of cells and a thick one a tube with its line, so a slanted stick never breaks up.
- Every look is built once and shared through `VoxelShapes.cached`, keyed by what changes the look (a trap's kind, stone, bait group and state; a cup's item and sap rows; a compost heap's rows and whether it rotted; a log's species and size).
  Traps are built behind the loading screen (`TrapVoxels.prewarm`).
- `TrapVoxels` (new) and `StoreVoxels` (new) hold the trap and store builders; `SapViews`, `RackModels`, `HaulerMeshes` and `FireMeshes` build their parts in place.
  `PieceMeshes.trap_mesh`, `liner_mesh`, `mortar_mesh` and `compost_mesh` call them, and keep their signatures.
- Chert: the art generator's `tools_voxel.py` (project files) makes chert tones from neutral grey times `CHERT_RED`; `assets/models/voxelized.json` is regenerated from it and `tools/items/voxel_icons.py` re-renders the 8 icons that changed.
- Look only: nothing in the save or the rules changes.

## Tests

- New step `smoke_voxel_pieces`: rods stay whole, tubes are hollow, looks are shared; every trap kind and state, a sap tap with a hung bucket, the rack and loom frames, a loaded travois and sledge with a lashed log, fires at four stages with tinder, sticks and stones, baskets, a stocked pit, the drying rack, mortar, compost bin and liner have no cylinder, sphere, torus or capsule; liner water and compost rows change the look; the 8 tools' chert cells are in `CHERT_RED`'s ratios (none were on main).
- `smoke_deadfall`'s look checks read the voxel model now (the stone's height set and sprung, the baited look, slab bigger than rubble, the log), in place of `BoxMesh` and `CylinderMesh` nodes.

## Open

- Question 1030: sap scars to the side of a pack birch float just off its trunk (it is narrower than the tree's radius at bore height; seen before this change too).
- Question 1031: the built fallbacks drawn only when a pack or voxel model is missing still use cylinders.
