# Full-block walls (2026-12-22)

Step 5 of the simpler building plan (Block, question 2100 option C; `docs/roadmap/building-simplification.md`).
First draft; the recipes are Block's answer to question 2109 (a).

## What was built

- Three wall blocks placed like any block, one right-click each, with no facing or inset: `log_block`, `wattle_daub_block`, `mud_brick_block` (shape `full_block`).
  Each seals and covers its block, holds what is laid on it (a roof straight onto it), and comes back whole.
- Made in the hands (hold R): two wall logs pegged together; two wattle panels with four daub; four mud bricks.
- Mud bricks: `wet_mud_brick` (2 clay, 1 sand, 2 chopped grass make 2) dries in the open like unfired clay and turns into `mud_brick` when dry (`greenware.dries_into`, `Pottery.dry_stack`); it never goes into a fire (`Pottery.fires`).
- Turf walls are the sod block that already exists.
- Art: mud-brick faces (`wall_blocks_tex.py`), icons and ground models for the five new items (`wall_blocks_voxel.py`); the wattle-and-daub block reuses the daub face; the log block has faces of its own (three round bark logs), Block's pick of three versions, after he asked for a better one than the log wall's (versions in `previews/simpler-building/log_block_faces_v2.png`).
  Preview `previews/simpler-building/full_block_walls_v1.png`.
- Field guide: "Whole blocks" on the walls page; a source line for the mud brick.

## Tests

- New step `smoke_wall_blocks`: recipes and their parts, icons, one block state each, drying into a mud brick, no firing, made in the hands, placed in one click, stacked, a roof held on top, taken down whole.

## Open

- Question 2105 (when) is still open. Block approved the art (2026-12-22).
- No save version change: the block types are new names at the end of `data/blocks.json`.
