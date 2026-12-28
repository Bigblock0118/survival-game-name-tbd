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
  Every cobble shows one of four looks, picked by its id so it is the same for every player and after a reload: a ridged lump, an egg, a flat disc and an angular chunk (Block, 2026-12-27: "3-4 styles ... they are all still the same item so they can stack just visually show different"; `GroundLook.STYLES`).
  Looks are only the ground model: they never change the item, its stack or its icon.
  A new rock's cobble gets its looks by adding its tones to `STONES` and `EGGS` in `tools/items/bank_cobble_art.py` and running it; `GroundLook.variant` finds the `_egg`, `_flat` and `_angular` models by name, and `smoke_marker_stones` fails until every `*_cobble` has at least three looks.
- A rock needs an entry in `markers.rocks` (block name to stone material) or a stone material of its own name in the knapping stone's `by_material`; `smoke_marker_stones` fails on a rock the generator makes that has neither.
- Sandstone and shale are too soft to knap or strike into a hammerstone, like limestone (Block, 2026-12-25): the knapping pick list refuses them with the reason, and one struck on rock for a hammerstone crumbles and says why (Block, 2026-12-28).

## Ore lumps

- Over an ore block within `ore_depth` (6, the panning depth) under the soil, a lump of the ore's item lies on the ground, rarer than the stones.
- `markers.ores` maps an ore block to its item: `copper_ore` to the copper ore item, `coal` to coal.
- Grey copper ore leaves grey lumps the same way (arsenical copper, pull request 1079).
- Iron ore leaves no lumps (`markers.unmarked`): a few loose lumps made an iron pick with no bronze at all (Block, question 107101, 2026-12-28).

## Boulders

- Every boulder is a blob of varied size and shape, not a cube (Block, 2026-12-27: "make them all varied shapes and sizes instead of just large cubes"): `MarkerStones.lay_blob` picks a size class by its share, an ellipse turned any way, and a dome of columns higher in the middle with a little roughness, each standing on its own ground and never taller than its width allows.
- The erratics keep their places and chances (one chance per 40 m cell) and stay granite wherever they stand: carried in from elsewhere (Block, 2026-12-27, question 98401).
- Rock boulders are rarer (one chance per 96 m cell) and made of the local rock (`rock_under`), so one over sandstone is sandstone.
  They are never made of an ore.
- Classes are in `data/discovery.json` "markers" (`erratics.classes`, `boulders.classes`): a share, a radius range in blocks and a height range.
- Boulders are blocks, kept in `VoxelWorld.erratics` as a span and a block state (a column maps to `Vector3i(first y, last y, block state)`), written when their region is made and kept wholly inside it; breaking one gives that rock's rubble.
