# Plants easy to tell apart (2026-12-20)

Asked for by Block (2026-12-20): "Plants need distinct clear visuals to make them identifiable."
Branch `claude/project-thread-ays8ww`.
Previews shown to Block first (`plant-looks/` in the project files); Block chose "Use them all".

## What was wrong

- Eleven wild plants (nettle, ramps, dandelion, plantain, yarrow, mullein, rushes, reeds, cattail, hazel coppice and willow) were only crossed painted sprites; the cereals and sphagnum already had voxel models.
  Side by side in a meadow most of them read as more grass.
- The sprites' clear pixels are saved black, so their mipmaps mixed black into the plant: a few metres off, hazel, willow and nettle turned into black shapes, and thin stems and blades fell below the cut-out line and vanished.

## What changed

- Every stage of the eleven plants has two hand-built voxel looks (`tools/plants/plants_voxel.py` writes `assets/models/voxel_plants.json`, 84 models; `VoxelItems` merges them with its other cell models; `data/textures.json` models name them per stage).
  Each species keeps one strong shape and one key colour from the real plant: dark toothed nettle with green tassels, ramps' broad leaves on wine-red stalks and white flower balls, dandelion's flat jagged rosette with yellow heads and white clocks, plantain's ribbed rosette with brown rat-tail spikes, yarrow's feathery fronds and flat white (or pink) flower plates, mullein's silver woolly rosette and tall yellow spike, rushes' dense blue-green spikes with brown tufts, reeds' canes with level leaves and purple plumes, cattail's flat leaves and brown heads, hazel's grey-brown stems with round leaves and yellow catkins, and willow's straight wands with narrow silvery leaves, bare and orange in winter.
  Each model is built at the plant's typical height for its stage (as the cereals are).
- Far off (past 40 m), where a plant is still its sprite, `entity_textured.gdshader` undoes the black in a plant sprite's mipmaps (in sRGB) and counts its cover for more the smaller it is drawn (`SPRITE_COVER_KEEP`), so plants keep their colour and shape; tree leaf cards are not changed.

## Tests

- New `tests/smoke_plant_looks.gd` (step `smoke_plant_looks`): every stage of the eleven plants has two voxel looks of its own, on the ground at about the plant's size, and each plant near the camera is drawn through them; the sprite shader keeps the mipmap fix.

## Open

- Questions 1150 to 1152: tall grass around low plants, tall grass seed heads that look like ripe grain, and far sprites redrawn from the voxel models.
