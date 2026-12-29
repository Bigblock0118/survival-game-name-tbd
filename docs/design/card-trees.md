# Card trees (current design)

This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

Every species is drawn as painted leaf cards round real limbs and bark (Block, 2026-12-28: "go with card trees", "build all trees in the card style"; plan and what is still open: `docs/roadmap/card-trees.md`).

- A species with `tree.<species>~c<n>` entries in `data/textures/card_trees.json` is drawn from them; without, from its voxel trees (`voxel-trees.md`), which stay in the game's files.
  So taking that one file away brings the voxel trees back.
- They are built like voxel trees to the rest of the game (`VoxelTrees.is_voxel`): scaled to the tree's height, the trunk to its radius, three looks by distance, felled and cut from the standing mesh, the still trunk below 3 m.
- The shapes are `TreeModels`' own, two a species. A mesh has three surfaces, `trunk`, `branch` and `leaf`; the foot flares to the species' `ContactShade.foot_of`, with five short roots.
- About 2,200 to 7,800 triangles a tree, 900 to 2,500 in the lighter copy.
- Each species has one leaf picture (`assets/models/trees/card/<species>_leaves.png`, spruce a bough) and the game's bark picture pulled to the colour in `data/card_trees.json`; a birch's foot and a pine's upper trunk take a second bark.
- Cards are lit with normals pointing out from the crown's middle, so a crown reads as one rounded mass, and the dreary light applies.
  In autumn cards turn and fall in bunches; evergreens keep theirs and show spring shoots; wind is the voxel trees'.
- Making them again, in this order: `tools/trees/paint_card_leaves.py`, an import, `tools/trees/save_card_trees.gd`, an import, `tools/trees/bake_voxel_trees.gd -- cards`, an import.
  A new leaf picture's `.import` file says `importer="image"`; a far picture's copies the voxel ones'.
- Each species' `far_shade` evens the far view's brightness with the model's (measured side by side without fog, within a tenth).
