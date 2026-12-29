# Card trees

Chosen by Block on 2026-12-28 ("go with card trees"), after pictures of a card oak and spruce beside the voxel trees; then "build all trees in the card style" (Block, 2026-12-28).
Partly built: all 15 species are on branch `claude/project-thread-owsnbq` (pull request 1158), not merged.
The voxel trees are Kyle's recorded decision and stay on main until Kyle says yes (#1294.115804).
How they are drawn: [the design file](../design/card-trees.md).
Pictures of the trial: [a grove, voxel and card trees](../concepts/card-trees/grove.jpg) and [three looks side by side](../concepts/card-trees/three-looks.jpg).

## Built

A card tree is painted pictures of leaf clusters on flat panels round real limbs and bark, in the blocks' muted colours.
The trees keep their shapes' source (`TreeModels`), heights, trunk widths, felling and wind, and nothing about the world or the save changes.
All 15 species have two shapes, a lighter copy, a baked far picture, autumn colour and leaf fall, wind, the still trunk below 3 m, felling and cut trunks, and the dreary light.

## Next

1. **A frame-rate run on a real graphics card**, High and Low, against the voxel trees.
   Card trees have far fewer triangles, but see-through panels cost extra pixel work, which hasn't been measured.
   If they are slower, the panels are reshaped or the plan stops here.
2. **Block's look at all 15 and Kyle's yes**, then merge.
   The voxel files stay, so the voxel trees can be brought back.

## Still open

- Whether card trees replace the voxel trees (#1294.115804, Kyle's).
- Where trees turn into their far picture (#1294.115803); the frame-rate run gives the numbers for it.
