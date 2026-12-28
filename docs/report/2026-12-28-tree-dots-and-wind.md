# Dotted tree crowns and trees in the wind (2026-12-28)

Asked for by Block; pull request 1158.

- The dots came back with the voxel trees: the far view was brighter than the model (mostly the default specular) and a different shape, and the two were faded across each other, so each pixel where they differed showed sky.
- Hand-overs now overlap (the next look is whole before the one before fades), and the far view is matt with a measured brightness per species.
- The model now fades out over 2 m instead of 4, after the far view has faded in over 1.5 m. Dots still show in those 2 m: a crown's near side looks taller from below than a flat picture at its trunk. Leaning the picture toward the camera was tried and made it far too wide.
- Voxel trees bend and their leaves stir in the wind, near and far.
- Not tried on a graphics card, and frame time is not measured.
