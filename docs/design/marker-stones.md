# Boulders and marker stones (current design, first draft)

Asked for by Block (2026-12-27). This is how the game will work once this branch merges: an early draft that may change.
When a branch changes this system, it updates this file in the same pull request.
Plan: `docs/roadmap/marker-stones.md`. Code: `MarkerStones` (`scripts/world/marker_stones.gd`), placed by `GenPlacement`; boulders in `WorldGenerator._place_erratics`.

## The rock below

- `MarkerStones.rock_under(gen, x, z)` is the block `Geology.rock` gives at the first rock layer under the soil of column (x, z): the bed the ground sits on.
  Chert reads as limestone (a chert fleck is a chance, not the bed).
- It uses the same call `fill_column` makes, so it needs no list of rocks of its own: a rock added to `Geology.rock` is read at once.

## Stones on the ground

- One chance per `markers.cell` m cell (data/discovery.json "markers"), more where the soil is thin or the rock bare (`exposed`), none on water, inside a boulder or on a volcanic field (its basalt and obsidian stones are there already).
- The stone is the knapping stone (`chert_nodule`, one item for every stone, Block 2026-12-25) of the rock below: granite, limestone, sandstone or shale cobbles.
  Ridged lump or egg shape by id parity, as the other cobbles are (Block, 2026-12-26).
- A rock needs an entry in `markers.rocks` (block name to stone material) or a stone material of its own name in the knapping stone's `by_material`; `smoke_marker_stones` fails on a rock the generator makes that has neither.
- Sandstone and shale are too soft to knap or strike into a hammerstone, like limestone (Block, 2026-12-25): the pick list refuses them with the reason.

## Ore lumps

- Over an ore block within `ore_depth` (6, the panning depth) under the soil, a lump of the ore's item lies on the ground, rarer than the stones.
- `markers.ores` maps an ore block to its item: `copper_ore` to the copper ore item.

## Boulders

- The erratics stay as they were: granite from elsewhere, 2x2, one or two blocks tall.
- Rock boulders are bigger (3x3 with ragged corners, two or three blocks tall), rarer, and made of the local rock (`rock_under`), so one over sandstone is sandstone.
  They are blocks, kept in `VoxelWorld.erratics` as a span and a block state, written when their region is made; breaking one gives that rock's rubble.
