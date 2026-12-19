# Stutter pass: long frames when new land loads (2026-12-19)

Asked for by Block ("what can we do to reduce lag"); from a measured, ranked list he chose "stutter and per-frame costs" first.
Branch `claude/project-thread-hjo8hk`.
The plan entry is "Stutter pass" in `docs/roadmap/code-structure.md`; what to do next is question 900.

## What the player sees

- Walking into new country no longer freezes the game for a tenth to half a second each time a new stretch of land joins the world.
- Nothing looks or plays differently.
  The one visible change is that the HUD's meters and status badges refresh five times a second instead of every frame (question 901).
- Loading takes about half a second longer (every trunk thickness of the birch and oak models is built behind the loading screen).

## Numbers

Measured as in the frame hitches pass: the real game, headless, standing 10 s, walking 5 m/s for a minute, standing 20 s, with a timer on every `_process` and on the parts of `GameAuthority.tick` (a 4-core cloud machine, so the times are slower than a gaming PC's; the comparison is what counts).

| While walking | Before (main `b26561e`) | After |
| --- | --- | --- |
| Average frame | 21.1 ms | 13.1 ms |
| 95th / 99th percentile | 40.3 / 114.0 ms | 23.0 / 31.2 ms |
| Worst frame | 588 ms | 70 ms |
| Frames over 33 ms | 222 | 25 |
| Frames over 50 ms | 74 | 2 |
| Frames over 100 ms | 30 | 0 |

Standing still after the walk (regions still being made behind the player): average 19.9 to 12.0 ms, worst 375 to 44 ms, frames over 100 ms 12 to 0.

## What was slow, and what changed

Every long frame was tied to a new region joining the world.

- **A region's entities** (`GeneratedEntities.add_region`, 100 to 120 ms): a region made in the background queues its entities (`VoxelWorld.region_in_background`), and `GeneratedEntities.join_some` takes them in 64 at a time for `JOIN_BUDGET_US` (1.5 ms) a frame from the authority's tick.
  A region made at once and a save (`to_save`) take in whatever is still waiting first (`join_all`), so the joining order is kept and a waiting entity never reads as removed.
- **A region's caves** (about 110 ms carving, 67 ms tracing springs): `Caves.carve_region` is now `carve_begin`, `carve_some`, `water_some` and `carve_end`, which `WorldGenerator.step_job` runs as phases against its budget; a spring's search for water (`_spring_path_some`) keeps its flood and goes on next frame.
  Regions made at once run the same steps with no budget.
- **The region's column workers** took every thread, so a chunk fill started meanwhile waited behind them (up to half a second): they use `WorkerThreads.background_count()` threads, two fewer than the pool.
- **Rock carvings** (`WorldClues._update_carvings`, 110 to 220 ms; `Carvings.place_region` forcing the next region to be made): an outcrop whose search reaches land not made yet waits for it (`VoxelWorld._carve_wait`), its columns fill on the worker threads, the face search runs `CARVE_BUDGET_US` (2 ms) a frame (`Carvings.place_some`, `find_face_some`), and the clue marks treat a carving in ground nobody has filled as untouched instead of filling it.
  Sites appended by a region made inside another's search were lost before (the list was written back whole); `place_some` now reads the live list.
- **The chunk mesher** (`ChunkRenderer._dispatch`, up to 563 ms): a chunk ahead of the player whose columns weren't filled filled them on the main thread, and could wait on a whole region.
  It now starts up to `FILL_BATCH` (12) column fills on the workers and meshes the chunk when they are in (`VoxelWorld.mesh_columns_unfilled`, `mesh_columns_made`, `regions_ready`).
- **Tree tiles and near models** (`EntityViews`, 36 to 90 ms): a tile's tree shapes are built against the tile budget before the tile is put together (`_warm_tile`), new model meshes are built `MODEL_BUDGET_US` (3 ms) a frame, and every trunk thickness (`TreeGirth.all_paths`) is built in `prewarm_models`.
- **Animals** (`Animals.keep_population`, 40 to 80 ms on new land): the spawn check queues every species for every player and one is tried a frame (`queue_population`, `spawn_queued`).
- **Smaller ones:** floating items check for water before the item's data (36 to 56 ms spikes on new land); the snow series of the next degree of latitude is run a day's hours a frame (`Snow.warm_near`; 105 ms when crossing into it); the HUD's meters and badges every 0.2 s (`main.HUD_SLOW_S`; 2 ms a frame, with `felt_c` and the warmth breakdown worked out once instead of twice).

## Tests

- New step `smoke_lag_pass` (`tests/smoke_lag_pass.gd`): a spring's search and a carving's face search in steps find the same as in one go; a background region's entities wait, join in batches, come in before a region made at once and before a save; spawning spread over frames brings the same animals; a column listed by the mesher fills on the workers to the same ground; the snow series run ahead matches; every trunk thickness is listed for loading.
- `smoke_region_jobs` also compares the caves, cave springs and springs of a region made in the background with the same region made at once.
- Boot test: the HUD's meters refresh on their beat, and a direct update refreshes them at once.
- Full smoke test and boot test pass.

## Not done

- A few frames of 25 to 35 ms remain: one chunk column's entities placed for a background region (`WorldGenerator._place_some` checks the clock between columns), a dam check, a herd spawning.
- The animals' step costs a steady 1.3 to 2.7 ms a frame near a player.
- The drawing side wasn't changed.
  Counted at the start point on Medium: 4.3 million triangles in range (tall grass 1.6 million, built trees 1.5 million, the 20 nearest pack trees 0.6 million, ground 0.5 million).
  Block's F10 run had the debugger attached, which runs worker jobs one at a time, so a clean run (`run_without_debugger.bat`) is needed to rank what is left on his machine: question 900.
- The measuring tools (an instrumenter and walk, edit and triangle-count probes) are not in the repository; they are kept with the project's files.
