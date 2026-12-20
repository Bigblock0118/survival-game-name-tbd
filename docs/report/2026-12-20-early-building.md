# Early building materials (2026-12-20)

Asked for by Block (2026-12-20): "There needs to be some early game building materials that you can build simple structures with."
Block chose all six proposed materials, log walls included, and then building uses for sand, gravel and obsidian.
Branch `claude/project-thread-si9yuo`.

## The gap

On main, the cheapest wall (a wattle panel) took 12 withies and 3 poles, thatch took 24 reeds a block, posts needed felled raw timber, cut sod and dirt blocks needed a wooden spade, and loose dirt and rubble slumped.
Daub (Block, question 330) was decided but not built, and logs could not be placed.

## What changed

- Boughs lopped from trees and logs with E: bough roofs and brush walls (`Boughs`).
- Pole uprights, a post from one pole.
- Tamping loose dirt or clay into packed earth, and gravel into a gravel path (`Tamping`, `Trails.ground_speed`).
- Dry stone fitted from rubble with C, including obsidian (`DryStone`).
- Daub on wattle and moss or daub chinking on log walls (`WallFinishes`), wall logs hewn from raw timber.
- Cob from clay, sand and chopped grass.
- Field guide entry "First shelters" in the building chapter, and a source line for boughs.
- Art: block faces, icons and voxel ground models (previews shown to Block), and ground spot footprints for the new long items.
- E on a felled log with an axe or blade now lops a bough first; the felling test was updated to match (empty hands still describe the log).
- No save version change: new block types are appended and saved by name.

## Tests

- New step `smoke_early_building` (`tests/smoke_early_building.gd`): recipes, icons, block types, lopping and regrowth, bough roof on a rafter, brush wall, pole upright and log wall placed and taken down, daub and both chinkings, tamping dirt and gravel, the gravel path's speed, dry stone stacking without slumping and collecting back, cob columns and obsidian dry stone.
- Full smoke test in 4 shards: 0 failed. Boot test: done.
