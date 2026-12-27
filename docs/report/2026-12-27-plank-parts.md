# Plank building parts (question 95102)

Block chose "planks first" (question 95102 (a), 2026-12-27) and approved the weathered plank look the same day ("that looks better", after asking for rougher, more weathered boards).
First draft; part of round 2 of simpler building (`docs/roadmap/building-simplification.md`).

## What was built

- Three parts made from split planks, placed like the whole wall blocks:
  - `plank_block`: 4 planks, a whole block that seals and covers, holds a roof, insulation 0.5 (shape `full_block`).
  - `plank_floor`: 2 planks, a quarter-block-high piece (shape `plank_floor`) that carries what is set on it and seals and covers nothing, like a mat.
  - `wooden_stairs`: 3 planks, two half-block steps (shape `stairs`, property `facing`), rising away from the player; `Shapes.is_stairs` keeps them out of wall lines.
- Made in the hands with the plank picked in the craft list (hold R); the stairs' stringers are cut with a knife.
- Art: weathered boards with wooden pegs (no nails yet), block faces, icons and ground models from `tools/items/plank_parts_art.py`; provenance `docs/release/provenance/2026-12-27-plank-parts.md`.
- Field guide: a "Plank blocks, floors and stairs" page in the building chapter, and the three blocks in the Blocks tab.

## Tests

- New step `smoke_plank_parts`: recipes and plank counts, icons and models, block states, made in the hands, placed, stacked, a roof held on the block, stairs facing and step heights, taken down whole.
- `smoke_no_free_items` already walks every placeable item.

## Open

- Cut-stone and fired-brick blocks and a ladder are next in round 2 (question 95102).
- A plank floor does not seal or cover, so a room's ceiling still needs a roof; whether a floor should also close a room from above is not decided.
- No save version change: the block types are new names at the end of `data/blocks.json`.
