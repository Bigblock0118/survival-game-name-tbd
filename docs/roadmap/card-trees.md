# Card trees

Chosen by Block on 2026-12-28 ("go with card trees"), after pictures of a card oak and spruce beside the voxel trees; then "build all trees in the card style" (Block, 2026-12-28).
Built: all 15 species (pull request 1158).
The voxel trees were Kyle's recorded decision, and merging waited for Kyle's yes (#1294.115804).
On 2026-12-29 Block gave the go-ahead for the pull requests waiting on Block and Kyle, this one among them: "All of the ones waiting for me and Kyle are ready to go in."
Kyle has not commented on #1294, so it stays open for Kyle to say otherwise; removing `data/textures/card_trees.json` brings the voxel trees back.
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
2. **Kyle's own answer** on #1294.

## Still open

- Whether Kyle agrees that card trees replace the voxel trees (#1294.115804).
- Where trees turn into their far picture (#1294.115803); the frame-rate run gives the numbers for it.
