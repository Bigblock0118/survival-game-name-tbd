# Building on half-height steps (current design)

Asked for by Block (2026-12-20): "All blocks and building pieces should be placable on half blocks where it logically makes sense."
He chose "pieces reach down, blocks set in" on a card the same day, which changes his question 191 answer (pieces needed the step levelled by hand first).
This is how the game works right now: an early draft that may change.
When a branch changes this system, it updates this file in the same pull request.

- **A step** is a block whose upper half is open (air, or water on a river or pond bed) over solid ground in its lower half: a half-height ground or rock block, a bed half, or a block dug down to half height (`VoxelWorld.is_step`).
- **Pieces** (`Shapes.place`) aimed at a step's top, or into its open upper half from the side, go into the block above it and stand on it (`HalfSteps.piece_block`).
  How each one stands is the BlockRegistry `step` table, taken from its shape or from `on_step` in `data/blocks.json`:
  - **reach** (`STEP_REACH`): posts, wall panels, hurdles, drive fences, the chimney, the shutter and new upright pieces; the foot reaches 0.5 m down to the step, so the piece is 1.5 m tall there and its top stays on the 1 m grid.
  - **lie** (`STEP_LIE`): pieces no taller than 0.5 m (leaf litter, mats, bedrolls, blankets, slabs, paving) lie on the step, 0.5 m lower than on whole ground.
  - **sill** (`STEP_SILL`): two-block pieces (doors) keep their 2 m on the grid, over a threshold under its closed leaf, 0.5 m high and at least 0.3 m deep (BlockRegistry `sill` table, `VoxelWorld.sill_box`, drawn by the mesher in the door's colours); it is no higher than a half step, so you walk over it without jumping (Block, 2026-12-20).
  - **none**: roofs, ridge caps, rafters and beams (`on_step: none`) rest on their frames and don't reach down; a hanging piece (a stalactite) neither.
- **Nothing is stored:** the world says it (`VoxelWorld.step_drop`, `piece_boxes`), so no save change.
  Fill the step up and the piece stands on whole ground; dig the step out and it falls like any unsupported piece (`Shapes.supported(world, b, s)` counts a step under a piece that stands on one).
- **Drawing:** the mesher works out the same on its worker threads (`ChunkMesher._step_mode` from the padded cells): box-drawn pieces (posts, beds) get their foot boxes stretched or all boxes lowered, and model pieces carry the mode as the 14th entry of the mesher's `pieces` list (`PieceModels.STRIDE` 14), which `PieceModels.on_step` turns into a stretch from the piece's top or a 0.5 m drop.
- **Collision and aiming** follow it: `VoxelWorld.cell_blocks_box` tests a step's open upper cells against the piece above it, and `VoxelRaycast` hits the foot there and reports the piece's own block, so E, taking down and lying on a bed work as on whole ground.
  A sleeper on bedding lying on a step is on that bedding (`HalfSteps.piece_at_feet`, used by `Shapes.on_bedding`, `bedding_c`, `bed_rest`; `lie_point` is 0.5 m lower).
- **Whole blocks** (cut sod, dirt blocks) aimed at a dry half-height ground or rock block are set into the step, level with the whole ground beside it (`HalfSteps.sets_in`, `Digging.place_block`); the step's half block of soil is pressed under it.
  A whole block placed in the air above a step another way still sits on the grid there.
  Things laid cell by cell (loose earth, rubble, and the dry stone and cob of the early building branch) already fill a step's open half like any cell.
- **Refused:** a two-block-long piece (a bed or mat) with one end over a step and the other on whole ground ("needs level ground under its whole length"); tilling a half block (question 190).
- **Already fine on steps before this:** things set down as entities (fire pits, storage, racks, hives, compost bins, mortars, traps, woodpiles, workpieces) sit on the step's own top.
- **Leaf litter** is raked from a step under oaks and birches like from whole ground (`LeafLitter.under_trees` asks `ground_block`; until the 2026-12-21 bug check it read the step as cells and gave none on any slope), but not from the bed of the shallows.
- Smoke checks in `tests/smoke_half_steps.gd`. Open questions 1260 to 1263.
