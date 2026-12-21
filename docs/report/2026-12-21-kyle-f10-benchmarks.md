# Kyle's F10 benchmarks, shared for review (2026-12-21)

Kyle asked that all his benchmark results go to Block.
The raw reports are in `docs/benchmarks/kyle/`; this page is the summary.
All runs are on Kyle's PC (Ryzen 7 5800X3D, Radeon RX 5600 XT 6 GB, 2560 x 1440, High, `forward_plus`, debugger not attached).
No game code changed.

## F10 camera sweeps

| Report | Build / world | FPS avg (1% low) | Frame ms (GPU ms) | Draw calls | Mtris | Video MB | Nodes |
|---|---|---|---|---|---|---|---|
| 2026-12-15 03:26 | M1 era, Medium, 64 px window | 145 (138) | n/a | 0 | 0.23 | 0 | n/a |
| 2026-12-20 01:00 | big world, 300 m, before PR 300 and 316 | 25.7 (8.3) | 38.9 (30.9) | 4,460 | 20.6 | 6,839 | 40,165 |
| 2026-12-20 01:03 | same big world | 32.1 (11.4) | 31.2 (25.3) | 5,664 | 24.5 | 7,287 | 43,436 |
| 2026-12-20 01:04 | same big world | 31.4 (10.2) | 31.8 (25.1) | 5,533 | 22.9 | 7,275 | 43,279 |
| 2026-12-20 01:05 | same big world | 22.5 (7.2) | 44.5 (30.8) | 4,401 | 19.6 | 7,328 | 43,557 |
| 2026-12-21 17:35 (21:35 UTC) | new world, thinned grass, 304 m, grass 92 m | 40.4 (17.9) | 24.8 (14.3) | 2,460 | 8.3 | 1,725 | 5,959 |
| 2026-12-21 17:46 (21:46 UTC) | new world, thinned grass, 304 m, grass 92 m | 80.5 (25.9) | 12.4 (9.5) | 2,049 | 5.6 | 1,593 | 5,890 |

- Report names and the clock inside them are Kyle's local time (UTC-4); in UTC the two 2026-12-21 runs were written at 21:35 and 21:46.
  Kyle's PC had been given Block's `main` plus the PR 409 branch (grass thinning and the 128 m option) at about 21:34 UTC, ten minutes before PR 409 merged at 21:44, and the reports' own copy of settings shows `grass_m 92 m`.
  So both runs are most likely **after** the grass thinning, at 92 m, not a "before"; the report does not record a build or version, so this comes from the timing.
- There is no F10 "before" for the grass thinning: the 2026-12-20 reports pre-date PR 300 and 316 and the 1,024 m world with 40,000 nodes, so they are not comparable.
  The F10 run at 128 m (question 1632) is still owed.
- The two 2026-12-21 runs are not like for like: the second world had 137k entities against 88k, and the first run's frame was dominated by new land still loading (8.2 ms a frame in `new land`, against 0.01 ms in the second).
  The second run is the steadier one to compare against.
- The 17:46 report's "one setting changed at a time" table stops after "ambient occlusion off"; the run seems to have been ended early.

## One setting at a time (ms per frame, 8 s sweeps)

| Setting | 17:35 run | 17:46 run |
|---|---|---|
| as set | 25.25 | 11.63 |
| view distance 160 m | 23.45 | 9.97 |
| view distance 96 m | 11.70 | 9.33 |
| shadows off | 12.14 | 9.66 |
| shadow distance 60 m | 13.54 | 11.48 |
| firelight shadows off | 12.98 | 11.07 |
| ambient occlusion off | 11.18 | 9.69 |
| anti-aliasing off | 11.63 | not reached |
| render scale 75% | 15.79 | not reached |
| bloom off | 13.63 | not reached |
| grass distance 70 m | 15.11 | not reached |
| grass distance 46 m | 13.42 | not reached |

The first run's "as set" figure includes the new-land load, so its differences are partly noise.

## Our own measurements (cloud container, no graphics card)

- Performance patch (PR 316): tall grass detail levels cut grass from 15.0M to 4.4M triangles; Kyle's 2026-12-20 reports (before PR 300 and 316) were GPU-bound at 25 to 31 ms with 20 to 24M triangles and about 7 GB of video memory, animals 2.6 to 3.9 ms a frame.
- Regression check (headless walk, High): `main` at PR 335 took 66 ms a frame against 11 ms at PR 316, all in `ChunkRenderer` and new land (`Camps.stamp` ran for every camp on every filled column); PR 337 brought it to 10.4 ms.
- Grass thinning (PR 409), headless, six spots, High: 92 m before = 1,321 grass draws and 24.9M triangles; after, 92 m = 1,212 and 24.7M; 128 m = 1,290 and 25.9M.
  Grass step while walking 1.07 ms against 0.92 ms.
  These are counts, not real GPU times, so Kyle's F10 at 128 m (and a 92 m run known to be on the old grass) is the real measure.

## For Block to look at

- The `new land` part (8 ms a frame in the 17:35 run, worst 58 ms) while the world loads in.
- Shadows cost about 4 ms of draw time and the view distance 304 m to 96 m halves the frame in the loaded-in-progress run, so those are the biggest levers on this card.
- Whether 128 m grass should be High (question 1632), once the 92 m and 128 m F10 runs exist.
