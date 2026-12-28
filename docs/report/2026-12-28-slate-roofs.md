# Slate roofs (pull request 1007)

Asked for by Block (2026-12-28): give the slate in the ground (pull request 982) a use in building.

## What was built

- Item `roofing_slate` (`data/items/slate_roofs.json`): a roof covering, 4 to a block, 0.4 kg, 128 to a stack, with an icon and ground model (`tools/items/slate_roof_art.py`).
- Recipe `roofing_slate`: one slate slab splits into four, trimmed with a hammerstone, nothing else needed (Block, question 100701 (a)).
- Blocks `slate_roof` and `slate_cap` (`data/blocks.json`), copies of the bark roof and cap with the slate drop and insulation 0.25, using the thin bark roof shapes and a new texture `slate_roof` (`tools/ground/slate_roof_textures.py`). They take hips, valleys, layers and take-downs through the existing `Roofs` code, which needed no change.
- Slate roofs do not burn: no `data/fire.json` entry.
- The Roofs field guide entry names roofing slates, and the item has a guide source line and recipe link.
- No weight effect on the frame (Block, question 100702 (a)).

- Block saw gaps along the eave and up the gable end of a slate roof on stone block walls: every roof covering shares the same piece shapes, so thatch, bark and sod had them too. `ChunkMesher._roof_infill` now carries a full wall block's own texture up to the slab under a straight roof piece (an eave strip and a gable wedge each end); roofs over posts, rafters or model wall panels are unchanged.

## Save version

No bump: new block states and items only, the generator does not use them.

## Checks

`tests/smoke_slate_roofs.gd` (a found step): the recipe, the covering, the roof and cap states and their drops, that slate does not burn while bark does, that slate keeps less heat in than thatch, an extra layer, and a swing returning the slates, and the roof infill (6 extra triangles for a slate, thatch and bark piece on a wall block; none over a post).
