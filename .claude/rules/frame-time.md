---
paths:
  - "scripts/**/*.gd"
  - "tests/**/*.gd"
---

# Worker threads and frame time

These rules were moved here word for word from "Engine and code" in `CLAUDE.md` (decided by Block, 2026-12-24), so a session reads them only when it works on the files they are about.
They bind every agent exactly as they did there, and "Leave alone" in `CLAUDE.md` still covers them.
Claude Code loads this file by itself when a session reads or edits a matching file; other agents, and any session that changes such a file another way, read it first.

- **Worker threads** (WorkerThreadPool mesher and generator): call only static functions and touch only locals and packed arrays.
  Method calls on script objects, or reading another object's properties, from several threads were measured 8–17× slower.
  Never add to or remove from a `Dictionary` or `Array` while workers that read it are running: the storage can move under them and crash the game (not just give a wrong answer). `VoxelWorld` waits for its background fills (`prefill_poll(true)`) before it adds a chunk or column; new code that writes what fill or region workers read does the same.
- **Keep every frame short; spread work over frames (Block's hitch pass, 2026-12-18).** A hitch is one long frame, not a low average.
  Work that runs while playing either costs well under a millisecond or runs a little each frame against a microsecond budget (`ChunkRenderer.FLOW_BUDGET_US`, `TallGrassView.SCAN_BUDGET_US`, `EntityViews.TILE_BUDGET_US`, `SnowView.BUDGET_US`, `REGION_BUDGET_MS`, `WaterFlow.EDIT_BUDGET_US`, `FloatingItems.SCAN_BUDGET_US`, `Animals.FAR_BUDGET_US`) and checks the clock inside its loop, not only between big pieces.
  Background work (new land, tree tiles and models, grass and snow scans, the flow map, new beaver ponds) takes its time from one shared budget a frame: `FrameBudget.take(cap)` before its loop and `FrameBudget.spend(t0)` after it; the pool is what is left of the frame target (60 FPS, or the frame limit) after the rest of the frame, between 3 and 14 ms, and land a player is about to reach gets the region builder more (`take_region`; asked for by Block, 2026-12-21: "Fill up to the frame target").
  New background work joins it the same way; with no frame measured (tests) `take` gives the cap.
  Read the generator's column data through `VoxelWorld.column(cc)` or its readers (`gen_height`, `wdist`, `water_surface`...), never `world.columns.get` or `columns[cc]`: far columns are kept packed and unpacked on first read (question 1602, `docs/design/regions-on-demand.md`).
  On the host, a region far from every player lets go of its untouched generated trees, plants, items and logs (`FarEntities`) and takes them back before a player comes near: don't keep a generated entity's id to look up later far away, and a save treats a missing generated entity as removed only when `FarEntities.is_let_go` says it isn't let go.
  A region further out is stowed whole (`FarLand`): a slot of `world.generated_entities` can hold the entity's id (an int) instead of its dictionary, and a column's data or a placement cache entry can hold `FarLand.STOWED`; read them through `VoxelWorld.column`, `FarLand.cached` and `FarLand.ensure_entity`, which take the region back first (question 91008).
  Work that happens far from the player (a lightning strike the sky shows 768 m off, a beaver dam laid at the edge of new land) never reads blocks there: it asks `VoxelWorld.filled` first, and treats land no one has filled as the generator's (the spike pass, 2026-12-23: one strike held a frame for 140 to 270 ms).
  Reading a chunk column no one has filled yet fills it from the generator on the calling thread (about 5 to 20 ms here): skip columns the generator's data already answers (`VoxelWorld.filled`, `water_surface`, `gen_height`) or fill a known area first on all threads with `VoxelWorld.prefill(columns_near(...))`, or while playing start it without waiting (`prefill_start`, finished by `prefill_poll`; a waiting fill can sit behind a background region's workers for half a second).
  Ground changes that aren't a player's edit go through `Trails.lay_generated` (`VoxelWorld.quiet_edits`), so they don't wake water, dams or regrowth or clear caches keyed on `edit_count`.
  Look things up through an index (`EntityManager.item_ids_in_square`, `typed`, `within_xz`), never every entity near a player.
  The world is 320 blocks (20 chunks) tall and most of a column is sky: a loop over a column's chunks goes up to `VoxelWorld.levels(cx, cz)` (or `levels_ahead` for one not filled yet), not `size_chunks.y`, and a scan up or down a column starts or stops at `top_block_y` (Block, 2026-12-23; `docs/design/world.md`).
  Ask "what is near" (entities, a fire, its warmth or light, reach) through the shared helpers in `docs/design/near-checks.md`, so every system means the same by it.
  Load art the world will draw behind the loading screen (`EntityViews.prewarm_models`), and call `LoadProgress.at` in any loading loop over about a quarter of a second, so the screen keeps moving (`docs/design/loading-screen.md`).
  A long job that can't be made short keeps its place and goes on next frame: it takes a state dictionary and a budget and says whether it finished (`Caves.carve_some` and `water_some`, `Carvings.place_some`, `GeneratedEntities.join_some`, `Animals.spawn_queued`; the stutter pass, asked for by Block, 2026-12-19), and its all-at-once form (budget below 0) stays for tests, saves and regions made at once, with a smoke check that both give the same result.
  Work for land far from every player (a region made in the background) never lands in one frame, and its column workers leave threads free for chunk fills (`WorkerThreads.background_count()`).
  The chunk mesher doesn't fill columns on the main thread for a chunk ahead of the player: it starts the fill on the workers and comes back (`ChunkRenderer._dispatch`, `VoxelWorld.mesh_columns_unfilled`).
  To find a hitch, time each `_process` and the parts of `GameAuthority.tick` while walking through the real game, and look at the worst frames, not the average.
  The F10 benchmark's report breaks the frame down by part (`FrameTimes`); a new system that does real work every frame marks its part with `FrameTimes.add` or `lap`, so it shows there.
- The Godot debugger (editor F5) serialises worker threads.
  `WorkerThreads.count()` drops to 1 when it's attached.
  Take real thread numbers via `run_without_debugger.bat`.
