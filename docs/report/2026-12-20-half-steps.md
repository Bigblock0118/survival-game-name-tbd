# Building on half-height steps (2026-12-20)

Asked for by Block: "All blocks and building pieces should be placable on half blocks where it logically makes sense."
Branch `claude/project-thread-skanwj`.

- **Before:** every building piece (posts, wall panels, doors, the shutter, hurdles, drive fences, the chimney, beds, mats, slabs, paving) and every whole block (cut sod, dirt blocks) was refused on a half-height step: aimed at its top they needed "a clear 1 m space", and in the air over it "solid ground or a post under it".
  Things set down as entities (fire pits, storage, racks, hives, traps, woodpiles, workpieces) already sat on steps.
- **Block chose "pieces reach down, blocks set in"** (card, 2026-12-20), changing his question 191 answer, and asked that doors keep their 2 m over a walkable threshold.
- **What the player sees:** a post or wall on a step reaches down to it, its top level with the rest of the wall; a bed, mat or slab lies on the step; a door stands on a threshold you walk over; a cut sod block aimed at a step is set into it, level with the whole ground beside it.
  A bed or mat across a step is refused, and tilling a step still is.
- **How it works:** `HalfSteps` (placement), the BlockRegistry `step` table (`on_step` in `data/blocks.json`; beams `none`), `VoxelWorld.is_step`, `step_drop`, `piece_boxes` and `piece_over_step` (collision and aiming), `ChunkMesher._step_mode` and `PieceModels.on_step` (drawing).
  Nothing is saved: how a piece stands comes from the ground under it, so no save version change.
  Design in `docs/design/half-steps.md`.
- **Tested:** new step `smoke_half_steps` (`tests/smoke_half_steps.gd`); an audit of every placeable item on a step before and after.
- **Left:** open questions 1260 to 1263 (soil under a set-in block, a block placed over a step from the side, stretched textures, the threshold's look).
  The early building materials (PR 322: pole uprights, brush walls, log walls; its dry stone and cob are laid as cells, which already fill a step) and the two-block beds (PR 329) get this from their shapes when they merge; nothing to wire.
