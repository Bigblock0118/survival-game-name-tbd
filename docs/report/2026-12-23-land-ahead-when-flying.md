# Land made ahead of a flying player (2026-12-23)

Asked for by Kyle: "what is making me stutter when I fly".
It is on main and not from any open pull request; it falls under Block's question 540 (frame hitches), part (b).

## What was wrong

- The background region queue only reached 192 m past the distance at which a region is made at once, and was looked at every 5 s.
- A sprint (6.8 m/s) gives the builder about 28 s for that; flying (14 m/s) 14 s, and with Shift (35 m/s) under 6 s, less than one region takes.
- Nothing looked where the player was heading, so regions beside the player were made before the ones in their way.

## What changed

- The queue is looked at every second (`GameAuthority.REGION_CHECK_S`).
- `GameAuthority.region_ahead` gives the point a player reaches in 30 s at their present speed (at most 768 m), and `VoxelWorld.queue_regions_near` queues the regions along the way to it, the ones the player will need first.
- That point also makes the frame budget urgent sooner.
- Making a region at once (`ensure_regions_near`) is unchanged, and regions come out the same.

## Measured

A headless flight east from the start of the test seed, 40 m up, Medium, on a 4-core machine with no graphics card (so only the script side).

| flight | before (main 6606a5a3) | after |
| --- | --- | --- |
| 14 m/s, 120 s then 90 s | 6 stops of 2.2 to 8.3 s, average frame 26.3 ms | no stop, worst frame 111 ms, average frame 15.3 ms |
| 35 m/s (Shift), 90 s | a stop of 6 to 9 s at every region border | stops of 1 to 8 s, about a third less time stopped |

- With Shift the test machine makes regions (about 5.5 s each, three to a 512 m column) slower than the flight needs them; a faster processor has more room, which Kyle's PC will show.
- `tests/walk_test.gd` on High: 0 failed, worst frame 60 ms.

## Checks

- `tests/smoke_region_jobs.gd`: the region ahead of a moving player is queued first, a standing player's queue is unchanged, and the heading is worked out from movement (capped, none when standing, none after a jump).
