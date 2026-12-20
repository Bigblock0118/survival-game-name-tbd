# Quarter-block terrain (current design)

Part of "Current design" in `CLAUDE.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- Quarter-block terrain (Block's playtest notes, priority 6; Block chose half-metre steps; first draft): dry soil ends on a half-height ground block (`grass_half`, `dirt_half`, `sand_half`, `gravel_half`, `clay_half`, `packed_earth_half`; `half_of` in `data/blocks.json`, within the first 64 states) where the ground is halfway up a block, so hills rise in 0.5 m steps you walk up.
  One byte like a full block (no cell storage).
  `VoxelWorld.get_block` reads it as SUBDIV and `get_micro`/`get_cells` give lower cells of its full block and upper cells of air, so everything cell-aware works unchanged and the first dig makes real cells.
  Use `get_block_raw` to copy a block exactly (`set_block` refuses SUBDIV), `ground_block` for what the ground is made of (grass on a half block is grass), `is_half_block` for its height (top at y + 0.5) and `set_ground` to change ground type keeping the height.
  The mesher draws it as one half-height top plus 0.5 m sides with UV.y 0.5 (side texture shifted up in `blocks.gdshader`).
  Bare rock and river, stream and pond beds step in halves too (Block, question 192): rock half states (`granite_half` and the rest) come from the column marker `WorldGenerator.ROCK_HALF` and Geology, and bed halves (`sand_bed_half`, `gravel_bed_half`, `clay_bed_half`) have `half_top` water, so their upper cells read as water (`BlockRegistry` tables `half_top`, `bed_half_variant`).
  Banks taper into rivers, streams and ponds on a half block just over the water (`WorldGenerator.BANK_TAPER`, `BANK_DIP`; asked for by Block, 2026-12-19), and water drawn against a half block's open upper half and flowing into it is in `docs/design/water-in-the-world.md`.
  Tilling a half block is refused until it is levelled (Block, question 190); building pieces stand on it without levelling, reaching down to it or lying on it, and a whole block aimed at it is set into it (Block, 2026-12-20, changing question 191; `docs/design/half-steps.md`).
