# Ground items: models for everything, easier to see (2026-12-19)

Asked for by Block (2026-12-19): "A lot of items are either hard to see or still need texture when placed on the ground", naming bones and grass.
Branch `claude/project-thread-o1hqt3`.

## What was wrong

- 62 items had no ground model and lay as a one-colour shape (a rod, box, flat chip or a box model in a single colour): the copper tools, moulds and castings, the furnace parts, the crucible, the fireclay pot and bricks, the cloth and spinning items, the antler pick, stone maul and sluice, the travois and the plank sledge.
- Seen from standing height 2 to 4 m away, small things (a chert flake, bone splinter, feathers, cordage) were a few pixels across, and a bone a thin grey line.
- Fresh cut grass was turf green, so on grass only its two ties showed.
- Tall grass (about 0.9 m) hides anything dropped in a swath.

## What the player sees

- Every item lies on the ground as a voxel model in its icon's colours; a travois or sledge set down as an item is its hauler model.
- Small things are drawn larger on the ground (up to 1.6x), easing to life size for anything 60 cm or longer; in the hand, inventory and racks they keep their size.
- Fresh cut grass is a paler, yellower green with pale cut ends.
- Tall grass where something lies is pressed flat until it is picked up.

## How it works

- Art generator (project files `textures/generator/`): `ground_missing_voxel.py` gives `export_voxel_items.py` the boxes of the copper models (read from `copper_models.gd`), the mining tools, the fireclay pieces (`pottery_icons_voxel.py`) and the cloth items (`icons_cloth_voxel.py`), at real sizes, tools laid on their side (the exporter's new `side`); `assets/models/voxel_items.json` regenerated (60 new entries, `cut_grass` changed).
  `items_sheets_voxel.py`'s `rods_bundle` takes `ends` for the cut ends; the cut grass icon was redrawn from it.
- `VoxelItems.ITEM_SCENES` / `item_scene`: items drawn as a whole voxel scene (`travois` → `hauler.travois`, `plank_sledge` → `hauler.wooden_sled`); `EntityViews._model_pair` uses it.
- `GroundLook.scale_for(longest)`: `BOOST` 1.6 up to `FULL_BELOW_M` 0.12 m, smoothstep to 1 at `NONE_ABOVE_M` 0.6 m.
  `EntityViews._scatter_model_xf` (the near-model transform, moved out of `_rebuild_models`) scales items by `_ground_scale(path)` (the near model's longest side, found once per model; a pack model counts as life size until its mesh is built, then the models are rebuilt).
- `TallGrassView._draw` reads the items in the column (`EntityManager.item_ids_in_square`) and draws a stand with one on its block at `GroundLook.GRASS_FLAT` of its height (`_stand_instance`, moved out of `_draw`); each drawn column keeps a hash of its item ids (`isig`), compared every `EDIT_CHECK_SECONDS`, and redraws (no rescan) when it changes.

## Tests

- `tests/smoke_ground_items.gd` (step `smoke_ground_items`): every item has a ground model; the 60 new ones are centred multi-colour box models and tools lie flat; the travois and sledge use their hauler scenes; `GroundLook` boosts small and not big things, a chert flake is drawn 1.6x and a hewn beam life size; cut grass is much paler than the turf; a stand with a bone on it is pressed flat and stands back up when it is picked up.

## Open

- Question 922: cloth item sizes on the ground.
- Questions 920 and 921 answered by Block (2026-12-19): larger on the ground and pressed grass, as built.
