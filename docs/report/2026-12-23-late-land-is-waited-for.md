# Late land is waited for, not made in one frame (2026-12-23)

Asked for by Kyle: after pull request 644 flying inland was smooth, but along the coast it still froze.
It follows pull request 644 and Block's question 540 (frame hitches).

## What was wrong

- A region still being made in the background was finished in one frame as soon as a player came within 512 m of it (`keep_m + ENSURE_AHEAD_M`).
- At the coast a region takes 7 to 10 s to make in the background on the test machine, and a winding flight needs them faster, so the game stopped 3 to 12 s at a time.
- The same happened on main and in the all-PRs test build, so it was not from an open pull request.

## What changed

- While playing, only a region within 96 m of a player is made at once (`GameAuthority.ENSURE_NOW_M`).
- The chunk mesher waits for a region that is queued or being made (`VoxelWorld.regions_coming`): that land shows a little late and the game keeps running.
- Animal spawning skips spots in a region not ready; the paint scan skips columns no one has filled. Both had made a region at once.
- The background queue puts first the regions in a moving player's direction of travel, ahead of land beside or behind them.
- Land a player has almost reached (within 320 m and still being made) gets the builder 20 ms a frame (`FrameBudget.PRESSING_REGION_US`).
- A world's start is unchanged. Regions come out the same: no save or generation change.

## Measured

Headless, Medium, 4 cores, no graphics card (script side only), 90 s flights.

| flight | before (main with pull request 644) | after |
| --- | --- | --- |
| coast, 14 m/s, after a jump to the shore | stops of 31 s (after the jump), 11.6 s and 3.5 s | no stop, worst frame 120 ms |
| inland, 14 m/s | no stop, worst frame 111 ms | no stop, worst frame 127 ms |
| inland, 35 m/s (Shift) | about 33 s stopped | 7 to 15 s stopped, a stop only at a region's edge |

- In the all-PRs test build (regions take 11 to 14 s there), a 150 s coast flight: one stop of 5 to 6 s with the first version of this change, none with the direction-of-travel order and the pressing share (worst frame 133 ms).
- `tests/walk_test.gd`: 0 failed on High (worst frame 75 ms) and on Low with 2 threads (worst 89 ms).

## Checks

- `tests/smoke_region_jobs.gd`: a region queued or being made counts as on its way and one no one queued doesn't; the paint scan fills nothing in land no one has filled.
