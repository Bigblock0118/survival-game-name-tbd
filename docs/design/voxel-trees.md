# Voxel trees (current design)

This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- Card trees are drawn in their place (Block, 2026-12-28; [card-trees.md](card-trees.md)); the voxel trees' files stay, and what follows is how they draw.
- Every standing tree is made of 10 cm voxels in its species' natural shape (Kyle, 2026-12-28: "dont make the trees square just make them for voxels", then "use these trees" on the preview with 10 cm cells everywhere).
  Block's view of the oaks and birches, passed on by Kyle the same day: "way better good job".
  That replaces Block's 2026-12-19 choice of the older pack birch and oak over the first voxel ones (20 cm cells).
- The shapes are the ones the game already had, cut into cells: `TreeModels`' trees for thirteen species, Block's birch and oak pack models for those two.
  Birch and oak have one shape each, the others two; a tree takes one by its id (`VoxelTrees.model_key`).
  Pine keeps its forest shape and its broad open-ground one.
- To the rest of the game they are pack trees (`trees-and-felling.md`): models `tree.<species>~<n>` in `data/textures/voxel_trees.json`, found by `TreeBark.pack`, scaled to the tree's height, the trunk widened or slimmed to its radius (`TreeGirth`), leaned and turned by the tree's own numbers.
  A species without such an entry is drawn as before, from `tree.<species>` or its built parts, so taking the file away brings the older trees back.
- Every kind has real branches from the trunk out to its leaves (Kyle, 2026-12-28, looking up a spruce: "add branches inside the trees"), made by `tools/trees/voxel_trees.py` (`branch_out`).
  Spruce and larch have rings of thin branches all the way up, the low ones dead, short and bare, from 2 m up.
  The others have five to eight big limbs that leave the trunk under the leaves and fork twice; birch and oak keep the branches of the model they were cut from.
  A crown with limbs is a shell of leaves about 0.9 m thick, open underneath, with leaves round the twigs' ends, so the limbs show from below and the outline stays the same.
- A trunk thicker or thinner than the model's is so all the way up: in full to 0.3 of the height, less and less to the top (the `girth` heights in `data/textures/voxel_trees.json`), so it narrows evenly (Kyle, 2026-12-28: "thick to thin tree should be smoother"; it used to end at 0.3, a bottle's shoulder).
- Three looks by distance, handed over by the usual dither: the full model within 12 m, one with 20 cm leaf cells (the same 10 cm wood) to 25 m, and a baked far view beyond.
  Each hand-over overlaps (Block, 2026-12-28: dotted leaves): the next look fades in while the one before is still whole, and only then does that one fade out, so the sky never shows through a crown where their shapes differ (`EntityViews._tree_far_in`, `_set_tree_fades`).
  The far view is matt like the model and each species has a brightness to match it (`data/voxel_trees.json` "far_shade", measured side by side).
  The far view fades in over 1.5 m and the model then fades out over 2 m, so a tree at the usual distance is dithered over 23 to 25 m instead of 21 to 25.
  Dots still show in that stretch: a crown's near side looks taller from below than a flat picture at its trunk, and the two don't match leaf for leaf.
- Trees move in the wind (Block, 2026-12-28; `tree_wind.gdshaderinc`, the globals the grass uses): above 3 m a tree bends downwind, about 15 cm at the top of a 10 m tree and 45 cm at 18 m in a full wind, and its leaf cells stir a few centimetres.
  Below 3 m the trunk is still, where nests, sap taps and blazes are drawn and an axe lands.
  The far view takes the same bend, easing off from 60 m to 100 m, and shadows move with the trees.
  The Graphics option Tree detail distance scales both: 25 m at 60, about 19 m at 45, 12.5 m at 30 (Low), with the full model within at most 60% of that (`EntityViews.set_tree_distance`).
- Within 12 m a tree throws its shadow from the lighter copy, not the full model, since the shadow passes draw every triangle again (`EntityViews._tree_throws_shadow`; `light_copy` in `voxel_tree.gdshaderinc`).
  There the lighter leaves move 15 cm away from the light, so they don't blotch the finer crown in front of them.
- A mesh file (`assets/models/trees/voxel/*.res`) holds only the cells' outer faces, joined where they lie flat, in up to three surfaces: `trunk`, `branch` and `leaf`.
  The trunk's faces are left one per cell, so widening it opens no cracks.
  Wood is meshed as if there were no leaves, so a bare tree has no holes.
- The meshes carry no colours.
  `voxel_tree.gdshaderinc` gives each cell one of four tones by where it is, from `data/voxel_trees.json` (bark, upper bark, leaf, and how the bark tones lie), and shades the crown in soft masses.
  Leaves turn, and fall whole cells at a time in clumps, on lines both copies share; evergreens show lime shoots in spring (`season.gdshaderinc`).
  `voxel_tree_open.gdshader` is the same with both sides drawn, for leaves that fall and for a cut trunk.
- The mesh is drawn as loaded, never copied (`ModelMeshes.merged`, `EntityViews._faded_tree_mesh`): all 28 shapes with their lighter copies are about 165 MB of points and indices.
- Trees come in soon (Kyle, 2026-12-28: "trees are slow"; `EntityViews`):
  every voxel tree within reach of the camera is drawn in the same frame, since its mesh is loaded behind the loading screen, not one or so a frame;
  `build_near_now` draws them before a world shows;
  the far trees of tiles still waiting are drawn ahead of their plants and stones (`_trees_first`), in place of a whole tile that frame unless the tile is within 64 m;
  and the far pictures of every kind are loaded behind the loading screen (`VoxelTrees.prewarm`).
- A felled tree goes over as the standing mesh drawn twice (`VoxelTrees.fall_piece`): the trunk above the cut, which goes when the log shows, and the crown, which sinks away.
  A cut's outline comes from the low trunk's points (`VoxelTrees.trunk_points`).
- A far view leans away from the light in the shadow pass (`tree_impostor.gdshader`), so its own shadow no longer draws a straight dark line down half the crown.
- Making them again after a change of shape, in this order (each tool's first lines have its command): `tools/trees/dump_tree_shapes.gd`, `voxel_trees.py`, `save_voxel_trees.gd`, `bake_voxel_trees.gd`, then an import.
  Changing only colours needs `data/voxel_trees.json` and the bake.
- Trial lighting, off in the game until Block has looked (`voxel_tree.gdshaderinc`; Block's tree audit, 2026-12-28): `crown_dome` and `dome_up` light the leaves as a rounded crown, `leaf_back` lets the sun through them, `foot_dark` darkens the wood in the lowest metre, and `noise_fade` (also in `tree_impostor.gdshader`) hands over with fine noise in place of the 4x4 grid.
  The far views and the bake don't have the lighting yet; give it to them before turning it on.
