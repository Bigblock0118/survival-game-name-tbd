# Code structure

Part of the plan in `ROADMAP.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. Record decisions, status and partly built work for this part of the plan here.

## Status

- **Block storage** (moved from the status table in `ROADMAP.md`, 2026-12-18): Step 1 (states, palettes, per-block data, saves by name): first draft built. Step 2, shapes (posts and bedding, support and falling): first draft built. Facing, two-block pieces, opening pieces, beams, rafters, sloped roofs and corner pieces: first draft on main (M5)

## Plan

- **Block storage that can grow:** Block decided that the plan leaves room for many block types with variants and properties (see "Blocks and materials"), so the world's block storage has to grow, in time for M5, where a good portion of the new block types arrive (decided by Block).
  How (decided by Block, 2026-12-16; question 13; design: [proposal](https://claude.ai/artifact/WdHk3AVJfrvwhCdqsCK2sL)):
  - **16-bit block states.** A new `data/blocks.json` defines each block type and its properties (species, condition, facing, shape), validated by `GameData`.
    A registry expands every combination into a numbered state at startup (up to 65,536), with property tables in packed arrays in `Engine` metadata for worker threads.
    Today's 20 materials come first, in today's order, so their numbers and the `VoxelDefs` constants stay; its fixed arrays become accessors.
  - **Chunk palettes.** Each chunk keeps its 1-byte block array and 8-byte cell arrays, now holding indices into a per-chunk palette of up to 255 state IDs (255 stays the subdivided marker).
    Every chunk starts with the identity palette for natural terrain, so the generator keeps writing raw bytes.
    Uniform chunks (all air, all one stone) store no array.
  - **Per-block data.** Values that change with game time and don't change the look (moisture, fertility, crop growth, curing) and links to larger objects (beam ID) live in a sparse dictionary per chunk, keyed by block or cell, stored as a value plus the game time it was set and computed when read.
    Anything the mesher or collision must see is part of the state ID instead.
  - **Saves.** Palettes are saved as block names, so new block types never break a save; unknown names load as a placeholder block and are reported.
    The rework bumps `SaveSystem.VERSION` once.
  - **Shapes.** A shape table (boxes in 1/16 m, plus sloped faces) is drawn by a separate mesher loop for non-full shapes only, and used by the voxel mover and raycast: `floor_cover`, `panel`, `post`, `fence`, `beam`, `roof`, and oriented `slab` and `stairs`.
    Shapes are 1 m blocks in the first version; cells stay cubes.
  - **Phasing (decided by Block):** (1) block storage, one branch with no gameplay change; then world generation phase 2 (chunk streaming) builds on it; (2) shapes (Block chose to build shapes before chunk streaming, 2026-12-16), with posts and bedding as first users and a benchmark case for a built-up chunk; (3) M5 building content, one system per branch.
- **Split up `game_authority.gd` (planned by Block; done before the rest of M4, decided by Block and agreed by Kyle).** It had grown past 1,150 lines, which made parallel work and reviews harder.
  It now keeps only the `request_*` gateway, shared checks and the wiring (about 700 lines), and forwards to focused helpers: `Digging` (cells, spade cuts, placing), `Felling` (trees), `Settling` (slumping, items settling) and `PlayerSurvival` (the M3 meters, death, eating, drinking and sleeping), besides `Gathering`, `Workpieces` and `Fires`.
  - New systems go in their own helper, not in `game_authority.gd`.
- **Split the crosshair box out of `main.gd` (planned by Block, bug-check ranking 2026-12-21; branch `claude/project-thread-lm3bzn`):** `_target_info` (about 370 lines) and `_rmb_action` (about 150) were where every new system added lines, so parallel branches collided.
  They now live in small per-system helpers in `scripts/ui/target_hints/` (`TargetHints`, `RmbHints`), with no change to any string or to the order of the checks.
  `tests/smoke_target_hints.gd` compares 1,748 looks with a golden file made from the old code.
  Where to add a hint is in `docs/design/target-hints.md`.
- **GDScript lint in CI (asked for by Block, 2026-12-22; branch `claude/project-thread-0jcu58`):** GDScript Toolkit's `gdlint` catches typo-like mistakes early (a variable set and never used, a result thrown away, `a == a`, a file loaded twice, misnamed variables) on every pull request, in its own small job beside the smoke shards (`.github/workflows/lint.yml`).
  It must not turn main red, so only problems a branch adds fail it, counted per file by rule and message (`tools/lint/gdlint_changed.py`), and style rules the code was never written to (line length, member order, return counts and others: 9,500 of the 9,563 problems on main) are off in `tools/lint/gdlintrc`.
  With those settings main has 70 problems (36 names, 19 unused variables, 6 thrown-away expressions, 5 double loads, 3 self-comparisons, 1 member name), listed by `--all`; they stay until someone fixes them (question 1931).
  `gdformat` stays off (question 1930).
  Rules for using it are in `CLAUDE.md` (Workflow).
- **Smoke test in parallel shards (2026-12-18):** the suite outgrew CI's single 15-minute run (main's 743e05d was cut off).
  Block approved raising the cap to 1500 s (PR 166).
  On top of that, `tests/smoke_test.gd` now runs as named, timed steps after a shared setup, and CI runs four shards side by side (`--shard=I/4`, split at `SHARD_STARTS`), each passing on its own, with one `smoke` job that passes only when all four do.
  Locally a plain run still runs everything.
  Rebalanced again 2026-12-18 (asked for by Block): `SHARD_STARTS` is `smoke_regions`, `test_save_load`, `smoke_crucible`, from the mean step times of three main runs (see `docs/report/2026-12-18-shard-rebalance.md`).
  The same branch fixed the boot test's 5 failures on main (laying a stick aimed at a pit wall after the digging; it now finds a block top first).
  Rules for adding steps are in `CLAUDE.md` (Workflow).
  A follow-up makes every script error during a run (a test file that doesn't parse, a call on null) fail its step through a `Logger`, after a broken test file was found to be skipped with the run still ending "0 failed" (reported by the weather thread).

- **Frame hitches pass (asked for by Block, 2026-12-18: "improve world rendering to reduce lag and hiccups"; branch `claude/project-thread-f02hzq`):** measured by walking the player 5 m/s for a minute through the real game with a timer on every `_process` and on the parts of `GameAuthority.tick` (a 4-core 2.1 GHz cloud machine, no GPU).
  The lag was main-thread hitches, not drawing.
  Before: 36.5 ms a frame on average, 645 of 3,570 frames over 50 ms, one 8 s freeze.
  After: about 11 ms, 44 frames over 50 ms, worst about 0.3 s.
  Nothing looks or plays differently.
  Fixed:
  - `Snow.anchor_hour` flipped between two hours as the clock moved (float rounding), so the snow series started again (~2,000 steps, ~70 ms) every few frames through `speed_factor`.
    Now worked out in whole years after the first midsummer (same values).
  - Game trails laid by `Trails.lay_generated` counted as player edits: they woke water flow and dam floods along the river (once 5 s), regrowth checks, and cleared the snow, shelter and cellar caches.
    They now write with `VoxelWorld.quiet_edits`.
  - The regions the authority's first tick made on the spot (an 8 s freeze a few seconds in) are made behind the loading screen and after a quickload (`main._ready_regions`, `GameAuthority.ENSURE_AHEAD_M`).
  - The water flow map (~300 ms) was rebuilt whenever any region was made anywhere; now only for regions over its window, and built 2 ms a frame while the old one shows (byte for byte the same map).
  - Smaller ones: floating items look only at items (`EntityManager.item_ids_in_square`) and skip dry unfilled columns; `ground_height_at` passes empty sky chunks whole (animal spawns); `Animals.wide_water` stops once its answer is known; a new region adds its trees to the tall grass shade lookup instead of rebuilding it from every tree; refills, carving searches and game-trail cells fill their columns on all threads (`prefill`); tall grass scans, snow cover and entity tiles run against a time budget each frame; pack models load behind the loading screen (`EntityViews.prewarm_models`).
  - Game trails on new ground walked their paths through chunk columns no one had filled, filling them one by one on the main thread (40-230 ms a cell).
    `Trails.seed_some` now looks ahead along the trails, fills the columns they reach on all threads a few a frame, and lays the cell once nothing more is needed; the heights it reads are kept while no block changes (`Trails.heights`).
    Those fills run in the background between frames (`VoxelWorld.prefill_start` / `prefill_poll`), since a fill that waited could sit behind a background region's workers for up to 0.7 s.
    The same trails come out.
    After this, a re-measured walk on today's main: about 12 ms a frame, 44 frames over 50 ms, worst about 0.29 s (a new region's entities).
  - Still there (next step, question 540): a new region's entities joining the world (~100 ms once a region), one tile full of trees (~20-60 ms now and then), chunk columns filled on the main thread when something first touches one (~5-20 ms each), and a region built at once when walking faster than the background builds them.
    GPU cost (draw calls, shadows, grass and tree counts) wasn't measured here: it needs a run on Block's machine (F10 benchmark).

- **Stutter pass (asked for by Block, 2026-12-19: "what can we do to reduce lag"; Block chose "stutter and per-frame costs" from a ranked list; branch `claude/project-thread-hjo8hk`):** measured the same way as the frame hitches pass, on main after it (walking 5 m/s for a minute, a 4-core cloud machine, headless).
  What was left was long frames whenever new land joined the world, plus a few steady costs.
  Before: 21.1 ms a frame on average while walking, 74 frames over 50 ms, 30 over 100 ms, worst 588 ms.
  After: 13.1 ms, 2 frames over 50 ms, none over 100 ms, worst 70 ms.
  Nothing looks or plays differently, except that the HUD's meters and badges refresh five times a second (question 901).
  **Decided (Block, 2026-12-20, Q901):** the HUD's meters and status badges keep refreshing every 0.2 s (as built).
  Built:
  - A background region's entities join the world over the next frames instead of in one (about 100 to 120 ms a region): `GeneratedEntities.join_some`, with a region made at once and a save taking in what is still waiting first.
  - A background region's caves are carved, traced for springs and given pools in frames of their own (`Caves.carve_some`, `water_some`; about 110 ms and 67 ms in one frame before), and its column workers leave two threads free (`WorkerThreads.background_count()`), so a chunk fill started meanwhile doesn't wait behind them.
  - Rock carvings: an outcrop beside land not made yet waits for it instead of making that region on the spot, its columns fill on the worker threads, and the face search runs a little each frame (`VoxelWorld._carve_next`, `Carvings.place_some`); the clue marks no longer fill far ground to check each carving (110 to 220 ms when new sites arrived).
  - The chunk mesher no longer fills chunk columns on the main thread for chunks ahead of the player (up to 563 ms when one waited on a region): it starts the fills on the workers and meshes the chunk when they are in (`ChunkRenderer._dispatch`).
  - Tree tiles build their tree shapes against the tile budget, near models build their meshes a few milliseconds a frame, and every trunk thickness of the birch and oak models is built behind the loading screen (`EntityViews._warm_tile`, `MODEL_BUDGET_US`, `TreeGirth.all_paths`).
  - Animal spawning tries one species for one player a frame (`Animals.queue_population`, `spawn_queued`; 40 to 80 ms spikes before), floating items check for water before anything else, and the snow series of the next degree of latitude is run ahead a little each frame (`Snow.warm_near`; 105 ms once).
  - The HUD's meters and status badges are worked out every 0.2 s instead of every frame (about 2 ms a frame).
  - Still there: single frames of 25 to 35 ms now and then (one column's entities placed for a background region, a dam check, a herd spawning), and the steady cost of the animals' step (1.3 to 2.7 ms a frame).
    What to do next is question 900 (`docs/questions/q900-stutter-pass.md`): the drawing side (4.3 million triangles in range on Medium, tall grass and the built trees most of it) was counted but not changed, and it needs a clean F10 run from Block's machine to rank.

- **F10 report says where each frame's time goes (asked for by Block, 2026-12-19, question 900; branch `claude/f10-breakdown`):** Block's clean F10 run (i7-12700F, RTX 4070, High, 3440×1440 window, no debugger, before the stutter pass) ran at 44 FPS, 22.6 ms a frame: GPU 10.4 ms and drawing on the CPU 5.3 ms, so about 17 ms a frame of main-thread time the report couldn't name.
  Block chose to name it before cutting anything.
  The camera sweep now times three spans of each frame from the engine's signals (every node's `_process`, drawing, and the time between frames: physics, input, the window, waiting on the GPU) and the game's big per-frame parts, which mark themselves through `FrameTimes` (`scripts/bench/frame_times.gd`): the parts of `main._process` and `GameAuthority.tick`, the chunk renderer, entity views, tall grass, carvings, animal bodies, the player, the HUD and the sounds.
  It also lists what there is to step and draw (entities, animals, nodes, chunks, physics bodies) and the graphics options used.
  The marks record only during the sweep; otherwise each costs one Engine metadata lookup.
  Next step: Block runs F10 once more (with PR 279 merged) and the fixes are ranked from that report.

- **F10 tries each graphics setting (asked for by Block, 2026-12-20, question 900; branch `claude/f10-settings`):** Block's run with the breakdown (High, 3440×1440, 37 FPS, 27 ms a frame) spent 18.8 ms of each frame in the engine's draw step on the main thread, of which the renderer measured only 5.3 ms as its own; the game's code took 8 ms.
  On Medium the draw step fell to 10.2 ms (75 FPS), with the renderer's own part at 3.0 ms.
  Block chose to find which setting costs it: after the main sweep, F10 reruns a short sweep with one graphics option changed at a time (view distance 160 and 96 m, shadows off, shadow distance 60 m, firelight shadows off, ambient occlusion off, anti-aliasing off, render scale 75 %, bloom off), lists the frame, draw step, renderer CPU and GPU time, draw calls and triangles for each, and puts every option back without saving.
  The benchmark also runs the game unpaused (Block's Medium run was paused, so the game's own work and the far chunks' unloading were missing from it) and says so in the report.
  The player's controls stay off for the whole run, the 3 s settling gaps between the settings rows too (2026-12-21, draw call pass): Block walked in those gaps, so each row of his earlier runs was measured in a different place, some with new land loading, and those rows (such as "shadows off" coming out slower) can't be compared; the main 20 s sweep was always locked.
  Next step: Block runs F10 on High, and the setting fixes or preset changes are ranked from it.

- **Second code review (pasted by Block, 2026-12-18; Block chose "all of it, file splits last"; branch `claude/project-thread-72mfio`):** each point was checked against main first; the `game_authority.gd` split, the `FORWARDED` check, idle fires and the animal caps were already done.
  Built: `EntityManager.near()` reaches any radius (it silently stopped at about 8 m, so predators, scavengers, walk-ins, the guard dog and room heat came up short); shared fire-near helpers (`Fires.fire_near`, `fires_near`, `warmth_near`, `light_within`, stage sets `LIT`, `WORKING`, `FLAMING`) used by every system that asked its own way; design note `docs/design/near-checks.md`.
  Measured animals and fires as counts grow and made them cheaper without changing behaviour: an animal's cover from a player is kept between frames (`AnimalSenses.cover_kept`; about 3 times cheaper per animal near a player), animals read wild fires from a kept list (`FireSpread.wild_fires`), fire spread reads flammable blocks from a table (`FireSpread.flammable_states`), and `VoxelWorld.surface_block_y` reads chunk arrays straight (about twice as fast).
  Also: a clearer message when a save from another build won't load (`SaveSystem.version_error`), co-op joiners on another build told before the world is sent, and the co-op checklist and host-only list in `docs/design/coop.md`.
  Questions 730 to 734 are in `docs/questions/q730-second-code-review.md`.
  - **Predator and scavenger ranges (decided by Block, 2026-12-19, question 730; built on branch `claude/review-answers`):** with `near()` fixed, lower the ranges toward what playtests had (about 12 m) rather than keep the full numbers: the fox's and wolf's prey `sense_m` (25 and 45 m), `scavenge.look_m` and `walk_ins.look_m` (30 m) in `data/animals.json`.
    Fox 12 m, wolf 16 m (past its 12 m rush), scavenge and walk-ins 12 m.
  - **Big grass fires without a hitch (decided by Block, 2026-12-19, question 732; built on branch `claude/review-answers`):** keep Kyle's `max_burning` cap of 300 and spread each game minute's spread rolls over the following frames against a microsecond budget, with the same outcome as now.
    `FireSpread` rolls each minute as a job over the next frames (`BUDGET_US`, `work` from `GameAuthority.tick`, `finish` before the next minute and before a save); a smoke check shows a budgeted run lights the same spots as an all-at-once run.
    Re-measured: a 300-spot fire costs about 7 ms on the minute's frame, then up to about 3 ms a frame for ~30 frames (was about 100 ms in one frame).
  - **Performance patch (asked for by Kyle, 2026-12-20; built on branch `claude/project-thread-6eqtyd`):** from Kyle's F10 reports (22 to 32 FPS at 2560 x 1440 on High, the graphics card the limit with 20 to 24 million triangles a frame).
    Tall grass was about 15 million triangles within 46 m, two thirds of what was drawn: it now has detail levels (`docs/design/tall-grass.md`), 4.4 million, and looks the same in the sheets in `docs/previews/grass/`.
    Wild animals more than 40 m from every player step ten times a second instead of every frame (`Animals.FAR_WILD_M`).
    Both are first drafts that may change after playtests; their distances are questions 1120 and 1121, and what was measured but not built is question 1122 (`docs/questions/q1120-performance-patch.md`).
  - **Walk frame-time check in CI (asked for by Block, 2026-12-21; built on branch `claude/walk-frame-test`):** `tests/walk_test.gd` boots the real game on High, sprints 45 s into land not made yet and fails on a frame over 300 ms or more than 6 over 100 ms, naming the parts of the frame; CI's `walk` job runs it and the `smoke` check needs it.
    With the camp bug of PR 337 put back it fails (worst frame 1.7 s, 138 frames over 100 ms); on main with PR 346 it passes (worst 113 ms).
    Faster than a sprint (8 m/s) the player outruns the background region building and a region is made in one frame (7 s here): next, one shared frame budget for background work (approved by Block, measure first).
  - **Shared frame budget for background work (approved by Block, 2026-12-21; he chose "Fill up to the frame target" from fixed 6 ms, fixed 10 ms or fill; built on branch `claude/frame-budget`):** `FrameBudget` gives every background part its time from one pool a frame, the frame target less the rest of the frame (3 to 14 ms), and the region builder 8 ms while land a player is about to reach is still being made (`GameAuthority.URGENT_AHEAD_M`).
    Measured first (sprint walk, cloud): the parts' own budgets added to about 26 ms and they averaged 10.8 ms a frame, over 16 ms in a fifth of frames.
    After (walk test, cloud): sprinting at 8 m/s no longer freezes for 7 s while walking (worst 85 ms; a frame of 0.9 s once when stopping right beside a region still being made); at a sprint the worst frame stayed about 110 ms and the average rose from 14.5 to 18.5 ms here, because new land now comes in faster while there is spare time.
    The frame target with no frame limit is question 903.
  - **Draw call pass (2026-12-21, from Block's F10 report: High, 28 FPS, 19.2 ms of the 35.5 ms frame in the engine's draw step but only 5 ms of it the renderer's own time; the coordinator passed it on with Block's yes to a lag thread; branch `claude/project-thread-wa87b7`):** the unnamed part of the draw step grows with draws: Godot 4.8's renderer replays every draw into the graphics card's command list when the frame ends (`RenderingDevice._end_frame`), outside the time it measures.
    A census on lavapipe at High (one view, hiding groups of nodes) found about 4,000 draws, half of them animals (every box part had its own mesh, so 58 animals made about 2,000 draws with their shadows), the ground's chunks about 850, `EntityViews`' tile MultiMeshes about 550 (1,400 of them, the far views four trees each) and the fallen logs about 300.
    Built: animal parts share one mesh per size so the renderer instances them (`AnimalModels._box`, `_sphere`); `EntityViews`' tiles are drawn a block of 4 x 4 tiles at a time (`TileBatches`), each tile's part still cut off at its own distance from the camera, so the picture is the same (0 pixels differed in the comparison shots); tiles marked out of range wait apart instead of being sorted every frame.
    Same view after: about 2,100 draws (animals about 530, tiles about 130).
    Next: Block's F10 run on this branch, then the ground's chunks (question 1550) and the fallen logs (question 1551) if the draw step is still well above the renderer's own time.
    Ground groups (question 1550, build now, decided by Block, 2026-12-21; same branch, report `docs/report/2026-12-21-ground-groups.md`): the ground's chunks in the middle distance are drawn a 64 m group at a time (`GroundGroups`), the near 48 m and the view's edge still chunk by chunk, so the picture is the same; about half the ground's draws went.
    Hidden chunks (question 1623, build now, decided by Block, 2026-12-21; branch `claude/chunk-culling`, report `docs/report/2026-12-21-chunk-culling.md`): chunks no line of sight from the camera's chunk can reach are drawn for shadows only (`ChunkCulling`, `ChunkVisibility`); the three measurements of question 1621 are in the same report, and greedy meshing (question 1622) fell under Block's bar.
    Next: leaving hidden chunks out of the group meshes, with a shadow-only mesh for a group that has hidden chunks (question 1552; decided by Block, 2026-12-21: build it now, without waiting for Kyle's F10 run; not built yet).
  - **Fallen log batching (question 1551, asked for by Block, 2026-12-21: do the three performance options as separate threads; branch `claude/project-thread-4hazjn`, report `docs/report/2026-12-21-log-batches.md`):** the logs lying in the world are no longer a node each.
    `LogBatches` joins the logs of a 256 m block into one MultiMesh of a unit cylinder (radius, length and bark layers in each instance's custom data, sized in `log_textured.gdshader`) and one baked mesh of their split lines and limbs, so a block draws in 2 or 3 draws instead of about 3 per log.
    A log being felled and a species without bark art stay nodes.
    A test field of 7,400 logs went from 8,900 to 9,700 draws to 36 to 53; 0.04 to 0.13% of pixels differ from main (far silhouette pixels, float rounding).
    Next: stumps the same way if the next census wants it (question 1670); the ground's chunks (question 1550) are another thread's.
  - **Research: how other voxel games stay fast (asked for by Block, 2026-12-21; docs only, branch `claude/project-thread-f6ol8j`, report `docs/report/2026-12-21-voxel-speed-research.md`):** Vintage Story, Minecraft and its performance mods, Luanti, Teardown, Valheim, Space Engineers and Godot's own advice, compared with our census and audit numbers, from public sources only.
    Nothing was built.
    It backs the middle-ring chunk merge (question 1550) and adds questions 1620 to 1629: a coarser far ground ring, three throwaway measurements first (greedy quads, hidden chunks, chunk video memory), greedy meshing, hidden-chunk culling, gradual mesh freeing, culling unseen animals, keeping 0.5 m the finest step, support and cave-in caching, and how the spec tiers are written (Minecraft's July 2026 recommended spec is the RTX 2060 and RX 5600 XT, our own target cards).
    Waiting on Block's answers; the spec-tier thread ("Set minimum, recommended and optimum specs") is the user of the spec table.
  - **Trim pass (asked for by Block, 2026-12-20, while his F10 settings run is pending; built on branch `claude/trim-frame-costs`):** calm wild animals more than 15 m from every player step ten times a second too (`Animals.calm_unseen`, `CALM_NEAR_M`, question 902), about 0.9 ms a frame less standing at the start.
    The HUD's hotbar slots (`ItemSlot.show_stack`), load bar colour and live minimap redraw only when what they show changes, instead of every frame; animal models that stand still skip their node updates (`EntityViews`).
    The HUD part saves drawing work on a real graphics setup, so it shows only in an F10 run, not in the headless probe.
  - **Far kept animals step less often (decided by Block, 2026-12-19, question 733; built on branch `claude/review-answers`):** kept animals more than 64 m from every player step a few times a second instead of every frame, each step kept short (split into small moves) so none can carry an animal through a thin pen hurdle.
    `Animals.step_all` steps them `FAR_STEP_S` (0.2 s, a slow frame's step) at a time; needs, breeding and pens run hourly from curing as before.
  - **What "a fire nearby" means (decided by Block, 2026-12-19, question 731):** keep the separate meanings in `docs/design/near-checks.md` (`LIT`, `WORKING`, `FLAMING`, `warmth_near`, `light_within`), each fitting what its system needs.
  - **Saves during development (decided by Block, 2026-12-19, question 734):** accept that a save version bump wipes older saves while the world keeps changing; the message says which build made the save and what to do.
    Carrying players into a fresh world (option b) stays an idea for before a wider playtest.
  - **File splits (Block chose to do these last, after pull requests 252 and 255 that edited both files merged):** `world_generator.gd` 2,181 to 1,558 lines, its column entity placement moved to `GenPlacement` (a hash of all 30,814 generated entities is the same before and after); `entity_views.gd` 2,642 to 1,858 lines, its fire, hauler and storage meshes moved to `FireMeshes`, `HaulerMeshes` and `StorageMeshes` (static functions given the generator or the views, like `PieceMeshes`).
    A new kind of generated entity goes in `GenPlacement`; a new placed piece's mesh in `PieceMeshes` or a helper of its own.
    Still large: the water network and column data in `world_generator.gd` (they run on the generator's worker threads, so moving them needs a timing check), and the tree and model drawing in `entity_views.gd`.
- **Repository bug check (asked for by Block, 2026-12-21; branch `claude/project-thread-k9stug`, report `docs/report/2026-12-21-bug-check.md`):** the whole smoke test, the boot test, the smoke steps in reverse order, a headless soak of the real game and a walking frame-time probe were run on main, and the 2026-12-20 merges were read.
  - Fixed there: `BlockRegistry.state_of` looked up every property's first value even when the caller gave one (0.3 ms a call, down to 0.004 ms); `GameData` now checks the early building item keys (`dry_stone`, `finish`, `tamp`, `lop`); stale status lines in `ROADMAP.md`, `README.md` and the seasons plan.
  - The walking freeze it found (`Camps.stamp` looking through every camp for every filled column) was found the same night by the lag thread and fixed by pull request 337.
  - **Follow-up fixes (asked for by Block the same day: "spread these fixes to relevant threads and work on making fixes"), on the same branch:**
    the six smoke steps that passed only after their neighbours (`test_water_world`, `test_m4_acorns`, `test_m3_survival`, `test_m2_gathering`, `test_loose_placement`, `test_shapes`) now pass alone with `--only`: the test player starts on the main site, and each step sets up what it used to inherit (a cut sod block, a felled tree, a pond bank of whole blocks, the water's top cell over a cattail).
    Making `test_shapes` stand alone found a game bug: no leaf litter could be raked from half-height ground, so none on any slope; fixed in `LeafLitter.under_trees`.
    The smoke test refuses a question number used twice (`tests/smoke_question_numbers.gd`), and both tests free the game's cached meshes and materials before they quit (`tests/exit_cleanup.gd`), so a log ends at its summary.
    `REPORT.md`'s header (tests, save version) was brought up to date at Block's request.
  - Handed to other threads: a frame-time check in CI and one shared frame budget (the lag thread), and splitting `main.gd`'s `_target_info` and `_rmb_action` into per-system hint helpers (its own thread).
  - Still as they were: four steps fail only when later steps run first (`smoke_m5_farming`, `test_digging`, `test_m2_crafting`, `smoke_grass_far`), which no real run does.
- **Efficiency audit against the plans still to build (asked for by Block, 2026-12-21; branch `claude/project-thread-y9qsxb`, report `docs/report/2026-12-21-efficiency-audit.md`):** an audit and ranked list only, no game code changed.
  - Measured on main `8678361`: a pen is flood-filled again for every kept animal each game hour (17 ms a call); power networks are worked out again after any entity anywhere is added or removed (22 ms at 1,000 shafts, about every frame while land is built); the curing pass steps about 5,000 entities every 5 s and none change (22 ms a pass); memory grows about 60 MB for each region built and is never given back; autosave compares every generated entity (112 ms); the built trees' far-view pictures use about 298 MB of video memory uncompressed and without mipmaps.
  - Planned-for costs: co-op sends every change to every player whole (before full co-op), a new placed system touches about 13 shared files (before the bronze and iron systems), turning parts are spun one node at a time (before kinetics), animal lookups scan every animal (with husbandry depth).
  - **Decided (Block, 2026-12-21, questions 1600 and 1601):** build the four quick fixes (pens once per pass, power networks keyed on drive pieces, curing skipping things that never change, autosave comparing only stepped land and writing on a worker thread), each its own small pull request; the built trees' far-view textures get before and after pictures first, and go in only if Block approves them.
  - Still open: question 1602 (memory given back); 1603 and 1604 are being built (below).
  - **Co-op sending less (Block, 2026-12-21, question 1604: before full co-op, trail deltas sooner; built early from "Work on each of these"):** branch `claude/project-thread-kng773`, report `docs/report/2026-12-21-coop-sync-traffic.md`.
    Built: trails, tall grass and dams go to clients as changes after one whole send (`StateDelta`), and so does each player (meters, inventory); entity and chunk changes go only to players within 448 m, the rest kept for each player until they come near (`NetInterest`); starting to host no longer hashes every entity (the first player to join does).
    Measured while one player sprints 512 m into new land: a client beside them gets 2.5 KB/s (5.3 KB/s before, and growing with the land walked), a client 1.5 km away 0.8 KB/s.
    Decided by Block (2026-12-21): every player keeps getting changes within 448 m whatever their view distance (question 1660), and changed entities and chunks still go whole (question 1662), until a playtest shows the traffic matters.
    Built since (question 1661; decided by Block, 2026-12-21: now; branch `claude/project-thread-ns40fj`): trail wear changes go only to players within 448 m of the worn column, the rest kept for each player and sent as the host has it when they come near (`NetInterest`).
- **System registry for placed systems (question 1603, decided by Block, 2026-12-21: build it now; branch `claude/project-thread-pqpnbr`; design `docs/design/system-registry.md`):** a placed system lists its hooks once in its own file (`system_hooks()`) and is named once in `Systems._list()`, and the shared dispatchers (E, hold E, right-click, kit placing, reach box, curing pass, left-click work, target box, right-click hint, views) ask `Systems` for it.
  - Built: the registry, with the mills, shafts and gears, powered machines and juice press moved into it (their lines in 12 shared files replaced by one registry line each); behaviour unchanged, checked by `tests/smoke_systems.gd` and the systems' own steps.
  - Built since (question 1650, decided by Block, 2026-12-21; branch `claude/project-thread-ns40fj-registry`): the sluice, compost bin, threshing floor and crushing stone moved into the registry as one small pull request, behaviour unchanged; each core placed type moves in only when a branch next changes it.
  - Built since (question 1651, decided by Block, 2026-12-21; branch `claude/project-thread-ns40fj-spots`): one shared "something there already" list for every placed thing (`PlacedThings`), used by every set-down that had its own list; each keeps its own radius. A play change: some things that could stand close together before can't now (a mortar by a beehive, a mill by a juice press, a drying rack by a mortar).
