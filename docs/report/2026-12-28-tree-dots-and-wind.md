# Dotted tree crowns and trees in the wind (2026-12-28)

Asked for by Block; pull request 1158.

- The dots came back with the voxel trees: the far view was brighter than the model (mostly the default specular) and a different shape, and the two were faded across each other, so each pixel where they differed showed sky.
- Hand-overs now overlap (the next look is whole before the one before fades), and the far view is matt with a measured brightness per species.
- The model now fades out over 2 m instead of 4, after the far view has faded in over 1.5 m. Dots still show in those 2 m: a crown's near side looks taller from below than a flat picture at its trunk. Leaning the picture toward the camera was tried and made it far too wide.
- Voxel trees bend and their leaves stir in the wind, near and far.
- Not tried on a graphics card, and frame time is not measured.

## Trial lighting on an oak and a spruce

- Block's tree audit describes the trees the voxel trees replaced. Its lighting ideas are tried on the voxel trees, as shader settings that are off in the game.
- At dawn, noon and dusk the oak shows a clear rounded, sunlit crown. The spruce changes little, and the dark trunk foot hardly shows on the oak's dark bark.
- Noise in place of the grid makes the dots less regular but doesn't remove them.
- Pictures come from a scratch script on the look-check scene of pull request 1153 (lavapipe). Nothing was measured on a graphics card.

## Painted leaf-card oak and spruce

- Block asked to compare them with the block trees. The trial's code has since become `tools/trees/save_card_trees.gd`, and all species are drawn that way on pull request 1158 (`docs/design/card-trees.md`).
- Block then asked for them in the current style ("build card trees with current design style make them look natural in our world", 2026-12-28): redrawn at 64 pixels a metre in muted colours, with the game's bark pictures, flaring roots and the dreary light.
- The card oak is now about 4,200 triangles and the spruce 2,900; the voxel models are 80,000 and 249,000 in full. See-through cards cost extra pixel work, not measured.
- Still missing before they could stand in the game: the seasons, a far view, felling and the lean, the girth and the other 13 species.
