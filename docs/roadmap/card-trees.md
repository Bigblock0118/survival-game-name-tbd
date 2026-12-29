# Card trees

Chosen by Block on 2026-12-28 ("go with card trees"), after pictures of a card oak and spruce beside the voxel trees.
Not in the game: the voxel trees are Kyle's recorded decision and stay until Kyle says yes (question 115804).

A trial oak and spruce are in `tools/trees/card_proto/` (first draft on main with pull request 1158).
Pictures: [a grove, today and card trees](../concepts/card-trees/grove.jpg) and [three looks side by side](../concepts/card-trees/three-looks.jpg).

## Build plan (proposed, waiting for Block's or Kyle's OK)

A card tree is painted pictures of leaf clusters on flat panels round real limbs and bark, at the blocks' 64 pixels a metre and in their muted colours.
The trees keep their shapes' source (`TreeModels`), heights, trunk widths, felling and wind, and nothing about the world or the save changes.

1. **Oak and spruce in a draft of the game.**
   A tool writes each shape to a mesh file, drawn the way voxel trees are now (`TreeBark.pack`, `TreeGirth`), so nothing is built while playing.
   They get what a standing tree already has: distance copies and a baked far picture, autumn colour and leaf fall, wind, the still trunk below 3 m for nests, taps and blazes, felling and cut trunks, and the dreary light.
2. **A frame-rate run on a real graphics card**, High and Low, against the voxel trees.
   Card trees have far fewer triangles, but see-through panels cost extra pixel work, which hasn't been measured.
   If they are slower, the panels are reshaped or the plan stops here.
3. **The other 13 species**, each with its own leaf picture and bark: ash, alder, beech, birch, crab apple, elm, hornbeam, larch, linden, maple, pine, wild cherry and yew.
4. **Swap them in** after Block's look at all 15 and Kyle's yes.
   The voxel files stay, so the voxel trees can be brought back.

## Still open

- Whether card trees replace the voxel trees (question 115804, Kyle's).
- Where trees turn into their far picture (question 115803); step 2's run gives the numbers for it.
