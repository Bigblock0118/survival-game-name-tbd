# Last non-voxel item art made voxel (2026-12-19)

Asked for by Kyle (2026-12-19); branch `claude/project-thread-hiqsch`.

- Audit: every item's icon, ground model and held model was checked for smooth art (glb face normals, code-built cylinders and spheres, and a look at all 411 icons).
- Icons: the 32 primitive tool pack icons were still renders of the smooth pack models; they are rendered from the voxel cells the game draws (`tools/items/voxel_icons.py`).
- Held: the ground axe, the ground adze (knee-hafted) and the panning dish are voxel cells made from their ground models (`held.<id>` in `data/textures.json`, `assets/models/voxel_items_extra.json` from `tools/items/items_voxel_extra.py`, merged by `VoxelItems`).
  First-person renders through the chop motion (Kyle: "make sure the animations work") show them held at the grip like the pack stone axe, the adze's blade lying flat and on the stone axe's head side.
- Ground items lying as plain shapes are covered by Block's ground items work (question 950 and on), so they are not changed here.
- Open: questions 960 to 962 (delete the unused smooth tool pack files, placed pieces built from round parts, chert colour on the voxel tools).
- Tests: `smoke_voxel_look.gd` checks the three held models.
- Previews: `voxel-items/` in the project files.
