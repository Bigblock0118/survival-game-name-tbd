# Trees made of voxels (2026-12-28)

Asked for by Kyle, who picked 10 cm voxels everywhere from pictures of two sizes; Block's view of the new oaks and birches, passed on by Kyle: "way better good job".

- All 15 species: 28 shapes, each with a full model, a lighter one with 20 cm leaves and a baked far view (`docs/design/voxel-trees.md`).
- They keep each tree's height, trunk thickness and lean, turn and lose their leaves with the season, and are notched, cut and felled like before.
- Triangles of a close-up tree: oak 80,000 (170,000 before), birch 45,000 (113,000), pine 65,000 to 145,000 (2,700), spruce about 250,000 (1,700), elm about 245,000 (4,200), the others between 45,000 and 170,000.
  The trees that used to be drawn from parts out to 60 m now turn into far pictures at 25 m, which wins some of that back.
- Close trees throw their shadows from the lighter copy, which looks the same side by side: five close trees went from 3.1 to 1.5 million triangles a frame, all passes counted.
- Far trees no longer have a hard shadow line down the middle of the crown.
- After Kyle's first try (RX 5600 XT: "the game runs fine"), three things Kyle asked for:
  - Branches inside the trees: rings of thin ones on spruce and larch, big forking limbs on the others, seen from under the crown.
  - Trunks that narrow evenly, where a thick one had a bottle's shoulder at about 0.3 of its height.
  - Trees that come in sooner. After a jump into a wood (headless, four cores) every close tree was there after 3 frames, where it took 17 to 25; the trees of 45 far tiles took about 14 frames instead of 44, and of 90 tiles about 36 instead of 90. The longest frames were about as before.
- Not measured: the frame rate in numbers and video memory on a real graphics card.
- No save version bump: nothing generated or saved changes.
- The older tree models, parts and far pictures are still in the game's files, unused while the voxel trees are in, so going back is taking away `data/textures/voxel_trees.json`.
- Checked by `tests/smoke_voxel_trees.gd`; the checks of the older trees run with the voxel ones taken away (`tests/older_trees.gd`).
