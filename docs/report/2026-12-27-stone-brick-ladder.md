# Cut-stone block, fired-brick block and wooden ladder (question 95101 option B)

Block chose option B on 2026-12-27 (new parts as well as see-it-work aids) and approved the art previews on the same day ("ok", after `previews/stone-brick-ladder/stone_brick_ladder_v1.png`).
First draft; the last of the new parts in round 2 of simpler building (`docs/roadmap/building-simplification.md`).

## What was built

- `stone_block` ("Cut-stone block"): a whole sealing block that holds a roof, insulation 0.35, from 8 rubble of one rock (limestone, sandstone, granite or basalt; four recipes `stone_block_<rock>` with one output), squared with a hammerstone and laid dry.
- `brick_block` ("Fired-brick block"): a whole sealing block, insulation 0.55 like the brick wall, from 4 fireclay bricks and 1 lime mortar. It uses the brick wall's faces.
- `wooden_ladder`: 2 poles, 8 sticks and 2 cordage, no rope. It uses the rope ladder's system (`RopeLadders`): an item with a `ladder` block (kind `wood`) is a ladder item, pegged at the top of an edge and climbed by walking into it. Its own voxel model (`LadderVoxels._build_wood`), its own target-box title and text.
- Block states are new names at the end of `data/blocks.json`, so no save version change.
- Field guide: a "Stone blocks, brick blocks and the wooden ladder" page in the building chapter, and the two blocks in the Blocks tab.
- Art: `tools/items/stone_brick_ladder_art.py`; provenance `docs/release/provenance/2026-12-27-stone-brick-ladder.md`.

## Tests

- New step `smoke_stone_brick_ladder`: recipe counts, icons and models, block states, made in the hands, placed, stacked, a roof held, taken down whole, the wooden ladder pegged on a stone ledge, its model and text, taken up whole.
- `smoke_rope_ladders` and `smoke_no_free_items` still pass with the ladder generalised.

## Open

- A ladder is only pegged from the top of an edge down; a ladder leaned from the ground up a wall is not built.
- Beam load colours and the "what would fall" warning (option A) are still not built.
