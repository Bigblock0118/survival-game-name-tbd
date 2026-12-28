# Trees made of voxels (2026-12-28)

Asked for by Kyle, who picked 10 cm voxels everywhere from pictures of two sizes; Block's view of the new oaks and birches, passed on by Kyle: "way better good job".

- All 15 species: 28 shapes, each with a full model, a lighter one with 20 cm leaves and a baked far view (`docs/design/voxel-trees.md`).
- They keep each tree's height, trunk thickness and lean, turn and lose their leaves with the season, and are notched, cut and felled like before.
- Triangles of a close-up tree: oak 76,000 (170,000 before), birch 42,000 (113,000), pine 58,000 to 168,000 (2,700), spruce about 235,000 (1,700), elm about 290,000 (4,200), the others between 41,000 and 190,000.
  The trees that used to be drawn from parts out to 60 m now turn into far pictures at 25 m, which wins some of that back.
- Far trees no longer have a hard shadow line down the middle of the crown.
- Not measured: frame rate and video memory on a real graphics card.
- No save version bump: nothing generated or saved changes.
- The older tree models, parts and far pictures are still in the game's files, unused while the voxel trees are in, so going back is taking away `data/textures/voxel_trees.json`.
- Checked by `tests/smoke_voxel_trees.gd`; the checks of the older trees run with the voxel ones taken away (`tests/older_trees.gd`).
