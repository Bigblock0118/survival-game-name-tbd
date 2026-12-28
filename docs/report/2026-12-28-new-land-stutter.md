# Stutter when new land loads (2026-12-28)

Asked for by Block (2026-12-28): the stutter when new land loads.
Main's Low walk check (2 threads) failed on one run of 7da41e2a with 7 frames over 100 ms, three of them "tick: new land (regions, entities joining)" at 72 to 166 ms.

## What took the time

Measured with the Low walk (`taskset -c 0,1`, worker pool 2) and timers inside the new-land steps, printing every frame over 40 ms:

- The search for a rock face to carve filled chunk columns on the main thread mid-search, 2 to 4 a frame at about 20 ms each (frames of 60 to 100 ms here).
  The search goes ring by ring over a square, but the columns filled before it were a disc, so the square's corners were left out.
- Starting a background region waited for every running fill batch in its frame (one frame 106 ms here), and the carving search's own fill did the same when it made new columns (66 ms).
- A region's last step laid out its abandoned camps, old work sites, band camps and entity ids in one frame (26 to 45 ms here).

## What changed

- `Carvings.search_columns` gives every column the search's square touches, 2 blocks past it; `VoxelWorld._carve_columns` and `Carvings.place_region` fill those.
  The search reads the same blocks, so it finds the same face.
- `VoxelWorld.fills_quiet` lets running fill workers run out instead of waiting for them in the frame: false while they run, with the renderer starting no new fill batch meanwhile (`fills_held`), and after `FILL_HOLD_CALLS` (20) such calls it waits as before.
  Starting a background region and the carving search's fill use it.
- `WorldGenerator.step_job` gives the abandoned camps and the old work sites a frame each, the same calls in the same order as a region made at once.

Nothing that the seed generates changes, so there is no save version bump and the generation golden file is unchanged.

## Result

Local Low walk, same container, main against this branch: worst walking frame 97 to 121 ms on main (one plain run, two with the timers), 73 ms with all three changes (82 ms with the carving and wait changes alone); frames where new land took over 30 ms went from 13 or 14 a run to 2.
With main merged in (e1e0536b9) the walk passes locally with 0 frames over 100 ms on both runs: Low worst 78 ms, High worst 92 ms (main locally 107 ms on High).
The container is about twice as fast as CI's runners, so CI's numbers are higher on both.
The biggest part left in the slowest walking frames is "trees and things (EntityViews)" (25 to 53 ms here), a separate follow-up.

## Tests

New found step `tests/smoke_new_land_frames.gd`: the search's columns cover its whole square, a search with them filled fills nothing more, and `fills_quiet` goes on at once with no workers out and within `FILL_HOLD_CALLS` calls with some.
`smoke_region_jobs` already checks that a region made in the background comes out exactly as one made at once.
