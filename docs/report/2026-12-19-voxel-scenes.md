# Old smooth models deleted; crops, campfire, haulers, tall grass and trees as voxel (2026-12-19)

Block's answers to questions 700-702 (2026-12-19); branch `claude/project-thread-kezgxs`.

- Question 700: the 108 smooth item models that the voxel items replaced are deleted (their `.glb`, `.import` and texture files), and the `held.<id>` entries for the torches, fat lamp, incisor chisel and wooden hoe name `voxel:<id>` (`HeldModels` and `BlockTextures` accept those paths).
- Questions 701-702: the wild barley and einkorn growth stages (two variants each), the four campfire stages, the travois and plank sledge, the four tall grass clumps and the birch and oak are hand-built voxel scenes (art generator `scenes_voxel.py` -> `assets/models/voxel_scenes.json`).
  - Each keeps its pack model's frame, part names and marker points, so `FireModels`, `HaulerMeshes`, `TallGrassView`, felling and `TreeGirth` work on them unchanged.
  - `VoxelItems.scene(key)` builds them; `ModelMeshes` takes `voxel:<key>` paths.
  - The trees use `pack_tree.gdshader` with vertex colours (`use_vcol`), and their leaf part still turns and falls with the season; one model is drawn near and far, and the birch and oak far views are re-baked from it.
- Block saw the previews (`previews/pack-voxel/scenes_before_after_v3.png` in the project files) and said "implement these" and "dont delete the trees yet": the smooth crop, campfire, hauler and tall grass files are deleted, and the birch and oak `.glb` files stay on disk, unused.
- Tests: `smoke_tree_pack.gd` (voxel trees near and far, vertex colours, leafy part, girth), `smoke_fire_art.gd` (voxel campfire and haulers), `smoke_farming_art.gd` (voxel crop stages and items).
