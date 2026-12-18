# World layout and generation (current design)

Part of "Current design" in `CLAUDE.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- World (world generation phase 1, first draft; 1024 m from phase 2, Block, Q32): a 1024 × 128 × 1024 map.
  Generating a world makes the generator's data per column (surface height, water distance, current, soil, water surface; `VoxelWorld.columns`, per chunk column, read only through `gen_height`, `wdist`, `flow_at` and `soil_at`), the water network and the generated entities; a chunk column's blocks are filled from that data the first time anything reads or writes it (`ChunkData.pending`, `VoxelWorld._fill`; `prefill` fills an area on all threads; tests that read `chunks[...].blocks` directly call `fill_all` first).
  Placement reads `WorldGenerator.gen_block`, never blocks.
  Columns no player has changed are dropped again beyond `keep_m` of every player (`unload_far`).
  Never touch a chunk with `chunk_at` just to check it: that fills it (`_chunk_raw` doesn't).
  The map is laid out in 512 m regions (`WorldGenerator.REGION`), each with four limestone outcrops (`_outcrops`).
  The first 1024 m map (`WorldGenerator.in_first_map`) keeps its strip layout: a river per region column stepping down from north to south (`river_center(z, seed, noise, rx)`), streams and fords per region, region (0, 0) the phase 1 layout (`STREAMS`, `OUTCROPS`, `FORD_Z`).
  Everywhere else water follows drainage basins (Block, question 161; first draft): `Basins` (`scripts/world/basins.gd`, static) splits the land into 2 km cells, each with a lake at its low point, ground rising from it to the ridges (`Basins.tilt_at`, the tilt every height and rock bed takes; workers use `cones_for` / `tilt_from`; 0 inside the first map), and rivers and streams as polylines with a never-rising water level per point running into it (`Basins.layout`, cached by `WorldGenerator._basin`; `_chans_of(region)` gives the channels reaching a region, rivers first; `_bfords_of` its fords).
  The first map's two rivers rise at springs north of it (`river_level` levels) and run on south into the start basin's lake.
  Lakes and wide ponds have lobed shores (`WorldGenerator.pond_r`).
  Lake outflows (first draft): a lake spills into the side neighbour basin that lies lowest by a drainage potential from the seed (`Basins.potential`, `Basins.drains_to`; the start basin neither spills nor receives; chains end in closed lakes).
  The outflow is a wide river channel (`"outflow"` key) in the spilling basin's layout, routed by a grid search round the hills over the lowest saddle (`Basins.outflow_path`, cached per seed on the generator's meta), falling a block at a time from one lake's level to the next's, with no spring; lakes step down along each chain (`Basins.level_of`: a closed lake at `SINK_LEVEL` 16, a block higher per lake up its chain, at most `CHAIN_MAX` 4; Block, question 641); the receiving basin keeps its rivers and streams out of its way (`"inflows"`, `"avoid"`).
  A chunk column never straddles a region edge.
  The map opens `WorldGenerator.SPAN_REGIONS` regions (about 8 km) on every side of the start (`VoxelWorld.set_span`; Block, questions 160 and 164), so positions go negative: check them with `in_map_xz` / `in_map_column` (from `min_blocks` to `size_blocks`), and use `floori` and `>>`, never `int()` or `/`, to turn them into chunk or region coordinates.
  Latitude is `WorldGenerator.latitude_deg(z)` (0 in the middle of the first map, about 5 km each way, held beyond).
  Outcrop centres are kept in `VoxelWorld.outcrops` (hints point to the nearest one).
