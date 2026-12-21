# 2026-12-21: building Block's in-world crafting answers

Branch `claude/project-thread-ooiaz7`, built on the answers branch `claude/project-thread-1zdww7` (draft PR 344).
Questions 1001, 1182, 1292, 1080, 1081 and 1083 are built.

## What was built

- **Cloth woven on the loom's upright web (Q1001).**
  The cloth's workpiece keeps the loom's facing (`loom_yaw`) and `HandWorkModels.web_frame` stands its mat on the warp plane.
  Aiming (`cell_at`), the row marks (`weave_lines`), the crossing box and the mesh all go through that frame, so a flat mat is the same code with a different frame.
  The web's aiming box stands a little proud of the loom's across the cloth, so aiming at the cloth picks the cloth.
  The loom draws no cloth of its own while its workpiece is drawn upright (`web.up`).
  Cloth warped before this stays flat; no save version bump (an optional key).
- **Parts shown beside the stock during assembly (Q1182).**
  `EntityViews._assembly_parts` draws every stack in a steps workpiece's `taken` as its ground model beside the stock, up to six, alternating sides.
- **Cooked food chars on the fire (Q1292).**
  15 game minutes after it is cooked, on a burning fire, a portion chars: quality drops to 40%, it is drawn near black, the fire says so.
  `VoxelItems.tinted_mesh` now tints cell models too (before, only box models browned).
  Numbers are in `data/fire.json` (`char_food_minutes`, `char_food_q_mult`), validated by `GameData`.

## Art, approved by Block ("those are good")

- Carved club, throwing stick and mallet (Q1080 b, Q1081 a, Q1082 a, Q1083 b): a smooth even taper to a rounded head, bark on the grip and peeled wood on the head, one oak look; the three entries in `assets/models/voxelized.json` come from `tools/items/club_tools_voxel.py` and the icons were re-rendered with `tools/items/voxel_icons.py`. Preview: `club-tools/club_tools_v1.png` in the project files.

## Tests

- `smoke_cook_views` (charring: timing, quality, look, redraw, no charring when the fire is out), `smoke_craft_look` (`assembly_parts`), `smoke_hand_work` (`_loom`: warping, frame, aiming, row marks, aiming box, a crossing woven).
