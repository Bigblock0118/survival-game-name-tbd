# Block states, palettes and per-block data (current design)

Part of "Current design" in `CLAUDE.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- Blocks are 16-bit **block states** from `data/blocks.json` (`BlockRegistry`; one state per combination of a type's properties, state 255 reserved).
  Chunks store 1-byte indices into a per-chunk palette (the first 64 states are every chunk's identity palette, so the generator writes raw bytes); uniform chunks share one array.
  Read block properties through `VoxelDefs.solid(m)`, `harvest_class(m)` and friends, or a table fetched once in hot loops; worker threads get tables through snapshots.
  A sparse per-block data layer (`VoxelWorld.set_block_data`) holds values with the game time they were set.
  Saves store palettes as block names; unknown names load as the `unknown` block.
  Today's 20 blocks must stay first in `blocks.json`, in `VoxelDefs` order.
  Half-height ground states (`half_of`) must sit within the first 64 states, so a new one goes before the first type with properties (`wattle_wall`), shifting the later states; saves keep them by name.
  `worn` (0 to 4) marks a ground top's wear for the path edges the mesher and block shader draw (see `docs/design/textures-and-models.md`).
