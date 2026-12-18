# World layout and generation (current design)

Part of "Current design" in `CLAUDE.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- World (world generation phase 1, first draft; 1024 m from phase 2, Block, Q32): a 1024 × 128 × 1024 map.
  Generating a world makes the generator's data per column (surface height, water distance, current, soil, water surface; `VoxelWorld.columns`, per chunk column, read only through `gen_height`, `wdist`, `flow_at` and `soil_at`), the water network and the generated entities; a chunk column's blocks are filled from that data the first time anything reads or writes it (`ChunkData.pending`, `VoxelWorld._fill`; `prefill` fills an area on all threads; tests that read `chunks[...].blocks` directly call `fill_all` first).
  Placement reads `WorldGenerator.gen_block`, never blocks.
  Columns no player has changed are dropped again beyond `keep_m` of every player (`unload_far`).
  Never touch a chunk with `chunk_at` just to check it: that fills it (`_chunk_raw` doesn't).
  The map is laid out in 512 m regions (`WorldGenerator.REGION`): each region column has its own river stepping down from north to south (`river_center(z, seed, noise, rx)`), and each region its own three streams joining it, four limestone outcrops (`_outcrops`) and three fords, all from the seed; region (0, 0) keeps the phase 1 layout (`STREAMS`, `OUTCROPS`, `FORD_Z`).
  A chunk column never straddles a region edge.
  The map opens `WorldGenerator.SPAN_REGIONS` regions (about 8 km) on every side of the start (`VoxelWorld.set_span`; Block, questions 160 and 164), so positions go negative: check them with `in_map_xz` / `in_map_column` (from `min_blocks` to `size_blocks`), and use `floori` and `>>`, never `int()` or `/`, to turn them into chunk or region coordinates.
  Past the first 1024 m rivers keep dropping south (`RIVER_STEP_OUT`) and the land tilts with them (`WorldGenerator.tilt`); latitude is `WorldGenerator.latitude_deg(z)` (0 in the middle of the first map, about 5 km each way, held beyond).
  Outcrop centres are kept in `VoxelWorld.outcrops` (hints point to the nearest one).
