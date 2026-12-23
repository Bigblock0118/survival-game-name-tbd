# Region queue: the land round the players first, after a jump across the map

2026-12-23, asked for by Kyle (thread "Speed up the all-PRs build": a speed pass comparing main with a test copy of main plus the open pull requests).

The combined copy ran like main at the start point, on the sea coast (pull request 519), on the granite moor (535) and in the wildwood (554): a sprint cost 23 to 28 ms a frame on both, headless on a 4-core machine with no graphics card, and making a region at once took the same time on both.
The one large thing the runs showed is on main itself: after a jump across the map the land ahead of the player was made at once.

- The probe (a copy of the walk test that first jumps to a place, stands 50 s, then sprints 306 m) froze twice on main at each far place: 8.7 s and 11.4 s at (3817, 1983), 14.5 s and 7.1 s at (-140, 1560), all in "tick: unloading, region checks" (`VoxelWorld.ensure_regions_near` making a region in one frame).
- Cause: `queue_regions_near` only added to the end of the background queue.
  The regions queued round the old place (the start point, 2 to 4 km away) were made first, each taking 10 to 35 s in the background, and the regions round the new place waited behind them until the player reached them.
  In play that is a respawn at a far camp or at the start point, and the F6 jumps.
- Fix: every check (each 5 s) `queue_regions_near` builds the queue again from the regions within reach of a player, nearest first; a region no player is near any more leaves the queue and joins again when someone comes back.
  The region already being made is finished as before.
- After: one freeze of 1.9 s at (3817, 1983) and one of 6.4 s at (-140, 1560), both the last of several regions that came into reach together.
- Smoke checks in `tests/smoke_region_jobs.gd`: after a jump the queue holds only the regions round the new place, nearest first, and a region two players are near is queued once.

Not fixed here (it is the "region built at once when walking faster than the background builds them" already listed under question 540):
a plain sprint east from the start point for 1 km, with no jump, still stopped for 1.3 to 3.4 s at each region border on this machine, where three regions come into reach together and the background makes one at a time in 10 to 12 s each against a lead of 192 m (28 s at a sprint).
Queueing 512 m ahead instead of 320 m did not cure the first border (1.8, 4.4 and 3.3 s) and helped the second (0.9 s), so it was left as it is.
The walk check stops at x = 397, just short of the first of these (x = 440).
These are numbers from a slow machine; a faster processor makes a region sooner.
