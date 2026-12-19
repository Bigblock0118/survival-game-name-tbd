# Last non-voxel items made voxel (2026-12-19)

Asked for by Kyle (2026-12-19); branch `claude/project-thread-hiqsch`.

- Audit: every item's icon, ground model and held model was checked for smooth art (glb face normals, code-built cylinders and spheres, and a look at all 411 icons).
- Icons: the 32 primitive tool pack icons were still renders of the smooth pack models; they are rendered from the voxel cells the game draws (`tools/items/voxel_icons.py`).
- Ground: the drop spindle, thread, cloth, cloth blanket, cloth tunic, leggings and cloak, cloth sack, cloth pouch and warp loom lay as plain shapes; they are voxel cell models (`assets/models/voxel_items_extra.json`, from `tools/items/items_voxel_extra.py`).
  A travois or plank sledge lying as an item is its voxel hauler scene.
- Held: the ground axe, the ground adze (knee-hafted) and the panning dish are voxel cells made from their ground models (`held.<id>` in `data/textures.json`).
- `VoxelItems` merges `voxel_items_extra.json` with `voxelized.json`.
- Open: questions 910 to 912 (delete the unused smooth tool pack files, placed pieces built from round parts, chert colour on the voxel tools).
- Tests: `smoke_voxel_look.gd` checks the cloth items' ground models, the haulers as items and the three held models.
- Previews: `voxel-items/` in the project files.
