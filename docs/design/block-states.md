# Block states, palettes and per-block data (current design)

Part of "Current design" in `CLAUDE.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- Blocks are 16-bit **block states** from `data/blocks.json` (`BlockRegistry`; one state per combination of a type's properties, state 255 reserved).
  Chunks store 1-byte indices into a per-chunk palette; uniform chunks share one array.
  The first 64 states are every chunk's identity palette (`BlockRegistry.IDENTITY_MAX`), so the generator writes those as raw bytes.
  The generator writes any later state too, at the same speed (Block, 2026-12-27, question 3823: "build the fix"): the fill workers give each chunk a short list of the later states it uses (`ChunkData.gen_extra`, bytes from 64 on), and `VoxelWorld._after_generate` adds that list to the chunk's palette when the fill finishes.
  So a block the generator writes (ground, its half block, rock) can be anywhere in `data/blocks.json`: a new one goes at the end like any other, and nothing has to be moved to make room.
  The column data that names a column's top soil and half block (`grounds`, `halves` in `VoxelWorld.columns`) holds full block states (`PackedInt32Array`), and a bare rock half top is marked `WorldGenerator.ROCK_HALF` (-1).
  Stalagmites and stalactites are still laid after the fill by `Caves.stamp`.
  Read block properties through `VoxelDefs.solid(m)`, `harvest_class(m)` and friends, or a table fetched once in hot loops; worker threads get tables through snapshots.
  `BlockRegistry.state_of(type, values)` gives the state for a type's property values; a value left out takes the type's first one, which is looked up only then (reading it for every property made one call cost 0.3 ms, and a camp's lean-to asks about thirty times; found in the 2026-12-21 bug check).
  A sparse per-block data layer (`VoxelWorld.set_block_data`) holds values with the game time they were set.
  Saves store palettes as block names; unknown names load as the `unknown` block.
  Today's 20 blocks must stay first in `blocks.json`, in `VoxelDefs` order.
  Half-height ground states (`half_of`) can be any state, like other generated blocks (before 2026-12-27 they had to sit within the first 64); saves keep states by name.
  `worn` (0 to 4) marks a ground top's wear for the path edges the mesher and block shader draw (see `docs/design/textures-and-models.md`).
