# F10 benchmark report

How the in-game benchmark (F10, `Benchmark` in `scripts/bench/benchmark.gd`) measures a machine and what its report says.
Raw reports from the developers' machines are in `docs/benchmarks/`; the reviews of them are in `docs/report/`.

## What a run does

- F10 turns the player's controls off for the whole run and runs the game unpaused, so every row is measured from the same spot with the game's own work going on.
- **It waits for loading first (Block, question 1921, 2026-12-22).**
  New land (regions made in the background, their carvings and their entities joining), chunk meshes and tree tiles have to stay idle for 3 s (`LOAD_IDLE_S`); it waits 120 s at most (`LOAD_MAX_S`).
  From the wait to the end of the run, land is only made out to `keep_m` + 320 m (`Benchmark.LAND_AHEAD_M`, `GameAuthority.region_ahead_m`), not the game's `keep_m` + 512 m: with the further band the wait ran past its two minutes on a slow machine (2026-12-28), and runs measured before question 3450 stay comparable.
  The report says how long it waited, or that land was still loading when it gave up and what was still loading (`Benchmark.loading_now`).
  The ASUS and M8 High runs of 2026-12-22 started right after a preset change and measured the loading of the longer view instead of High.
- Then meshing thread scaling, the single-chunk remesh time, a 20 s camera sweep (one full turn) and a short sweep for each setting changed on its own; every setting is put back afterwards.
- **A run takes about 3 to 5 minutes, and says which step it is on (Block, 2026-12-23).**
  Up to 120 s waiting for loading, the 20 s sweep, then up to 16 settings rows of 11 s each (3 s to settle and an 8 s sweep).
  The start message and the F6 button say "about 3 to 5 minutes" (they said about 25 s), and each step shows as a HUD message for about as long as it takes (`Benchmark._show_step`): waiting for loading, timing chunk meshing, the camera sweep, and "settings row N of M" with the row's name.
- The settings rows include the animal distance at Low's 96 m (`animal_m`, 2026-12-23), so a run shows what drawing animals further costs.

## What the report says

- **The machine:** OS, processor, graphics card and whether it is integrated or a card of its own (`Benchmark.gpu_kind`, from `RenderingServer.get_video_adapter_type`), window, preset, and whether the Godot debugger is attached.
- **Co-op (Block, question 2090, 2026-12-22):** a line saying the game was solo, a host (how many other players were connected) or a client, with each link's round trip and packet loss (`CoopBench.line`, from what `NetSession` samples once a second); his co-op host run showed a 43 ms frame every 4 s and nothing in the report said it was a co-op run.
  Under the sweep's frame rate, a co-op run also gives the kilobytes a second ENet sent and received during the sweep, over every link (`CoopBench.traffic`, ENet's own count).
- **The build (questions 1921 and 2092):** the commit and branch the game was run from, read from the clone's `.git` files without running git (`BuildInfo.commit`, which follows packed refs and worktrees); when there is no clone, `BuildInfo.line` falls back to the commit stamped into `scripts/update/build_commit.txt` by the export workflow or `git archive` (`BuildInfo.stamped_commit`), and says no commit is known only when neither is present.
- **The game time and the sun (question 1911):** the game day and hour and the sun's height at the start and end of the sweep and after the settings rows, and whether the sun or the moon casts the shadows (`Benchmark.sky_line`, from `WorldLighting.last`).
  Since the light casts its shadows in one split below 5° (question 3310), the sun's height changes the shadow pass little; the place does (thick forest draws about four times the open spawn's), so two runs are only comparable in the same place (question 3322, `docs/report/2026-12-23-low-sun-snow-measure.md`).
- **The sweep's frame rate:** average, 1% low and worst frame, draw calls and triangles, the renderer's CPU and GPU time.
- **The shadow pass on its own (question 1911):** the sun's shadow pass's draw calls and triangles a frame, from the viewport's own count (`VIEWPORT_RENDER_INFO_TYPE_SHADOW`); they are part of the totals above.
  The settings table has them for every row (`shCalls`, `shMtri`), and the line under it gives the shadow cost as the "as set" row minus the "shadows off" row (frame, drawing, GPU, draws, triangles).
- **Where the frame time goes:** each part of `_process` that marks itself with `FrameTimes.add` or `lap`, average and worst, the game tick's parts under it.
  **The animals line is split (Block, question 1920):** spawning (population checks), the players' speed and sneaking, near steps (every frame) and far and calm steps (ten a second); and inside those steps, senses (alarm distance and cover), herds, wolves and packs, and predators stalking.
  Those last four are part of the near and far steps' time, not added to it (`Animals.FT_*`).
  A part named `tick: A: B` is printed under `tick: A`.
  **Co-op's work is named (question 2090):** changes gathered (entities, chunks, players), the shared state checks (trails, grass, dams...), sending (who gets what, packing), positions and animals (15 a second), and other players' bodies (`RemotePlayers`); the names are `CoopBench.FT_*`.
  What ENet hands over arrives between frames (the engine polls the connection before any node's `_process`), so a client applying the host's changes and a host running other players' requests and moves are printed under the between-frames span as "of which ...", not as parts of `_process` (their names start `between: `).
  A host's send right after a client's request runs between frames too, but is counted in the co-op parts of `_process`.
- **The five slowest frames whole (Block, question 1850):** each with the frame's length, the three spans (every node's `_process`, drawing, between frames) and every part's time in that frame, as a tree like the breakdown (`FrameTimes.SLOWEST`; a part's own worst frame can't say which parts made the same slow frame).
- **Counts, settings, memory and video memory by kind,** as before.

## Notes for new code

- A system that does real work every frame marks it with `FrameTimes.add(name, t0)` or `lap`, so it shows in the breakdown and in the slow frames; a part of a tick part is named `tick: <part>: <piece>`.
- `FrameTimes` records only while F10 sweeps; otherwise a mark costs one `Engine` metadata lookup.

## The sun height and snow bench

`tools/bench/sun_bench.gd` (question 3322, 2026-12-23) boots a world from the test seed that is never saved, holds the game clock, and runs F10's camera sweep (`Benchmark._sweep`) at set sun heights (noon, 20°, 10°, 4°, 4° with two splits), at night clear and snowing, at noon snowing, and with shadows off, at the spawn and in the thickest forest within 256 m.
It needs no keys, so a thread can run it on a developer's PC without computer use: `godot --path . -s res://tools/bench/sun_bench.gd [-- --preset=N --sweep=S --spots=spawn,forest]`, windowed, with no other copy of the game open.
It writes `user://sun_bench_<date>.txt`.
