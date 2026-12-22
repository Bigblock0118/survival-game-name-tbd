# Kyle's F10 reports read against the hardware targets (2026-12-21)

Asked for by Block after Kyle shared his F10 reports (PR 415, `docs/benchmarks/kyle/`, summary `docs/report/2026-12-21-kyle-f10-benchmarks.md`).
Docs only; no game code changed.

## Which build the runs measured

Both runs (21:35 and 21:46 UTC, High, 2560 x 1440, 304 m view, 92 m grass) were made on `main` plus the grass thinning (PR 409), before PRs 410 (Low trims and joined far animals), 411 (ground groups), 416 (far entities let go) and 417 (shadow-only hidden chunks) merged at 22:34 to 22:38 UTC.
There are no Medium or Low runs.
The first run was taken while new land was still loading (8.2 ms a frame of `new land`); the second, after it had finished, is the one to judge by.

## What the steady run shows

- **Frame rate:** 80.5 FPS on average (12.4 ms), 1% low 25.9 FPS, worst frame 122 ms.
  The Optimum tier asks for 60 FPS or more on High: the average meets it at 1440p, the stutter does not.
- **What limits it:** the main thread, not the card.
  The card took 9.5 ms a frame (about 105 FPS on its own); the main thread took 12.4 ms, of which 7.5 ms is the engine's draw step (only 1.9 ms of it the renderer's measured part, the rest the replay of every draw at the end of the frame, which grows with draw calls) and 4.5 ms the game's scripts.
- **Draw calls and triangles:** 2,049 draws and 5.6 M triangles, against 4,400 to 5,700 draws and 20 to 24 M triangles in his runs of 2026-12-20.
- **Video memory:** 1.6 GB of the card's 6 GB (textures and render targets 347 MB, meshes 289 MB, other 957 MB), against 6.8 to 7.3 GB on 2026-12-20.
- **One setting at a time (steady run):** shadows off saves about 2 ms (735 fewer draws, 3 ms off the draw step, 2.3 ms off the card), ambient occlusion off about 2 ms, view distance 96 m about 2.3 ms.
  The first run's rows look like bigger savings (25 to 12 ms) only because the land finished loading during its first rows.

## What to cut next, most payoff first

1. The spikes behind the 1% low: the draw step's worst frame was 73.6 ms and the scripts' 39.9 ms (game tick 20.3 ms, `EntityViews` 12.1 ms), but the report can't say which made the same frame (question 1850).
2. The main thread's draw step: PRs 410, 411 and 417 already take draws off it (ground about 840 to 1,030 down to 420 to 600 a view in the census); a run on today's `main` tells how much is left, and the shadow pass is the next largest share (question 1851).
3. `new land` while loading (8 ms a frame on average, 58 ms worst in the first run): it costs the first minute after loading and walking into new land, which the walk test already watches.
4. Preset choices (ambient occlusion, 4x MSAA at 1440p) are Block's to make and only worth it if the card becomes the limit; at 9.5 ms it isn't.
5. Video memory needs nothing for now; the unnamed "other" 957 MB is the part to name if it grows.

## Open questions these runs were meant to settle

- **1552 (hidden chunks inside ground groups):** the card was not limited by triangles even before PRs 411 and 417, so its condition for building is not met; still open for Block to answer.
- **1632 (128 m grass on Kyle's card):** not settled; both runs are at 92 m, so a 128 m run and a 92 m run beside it are still owed.
