# Code review of main, 2026-12-23

Asked for by Block (2026-12-23: "Review all the code for errors and bugs").
Branch `claude/project-thread-yvqcih`.
Checked on main `e351e486`, then main `da767c01` (after pull requests 555, 562, 564, 567 and 569 merged).
The code merged in the last day was read first (world height 320, mountains, character customization, best materials, torch lighting, the water edge and dam slab fix, survival hints, falls, bug reports, the shorter co-op join), then co-op and the authority, save and load, world generation threading and the per-frame paths.
Earlier reviews (`docs/report/2026-12-21-bug-check.md`, `docs/report/2026-12-22-outside-review-check.md`) were read so their findings are not repeated.
No game code is changed in this branch: the one real bug found is in the water and beaver dam system, which an open pull request is changing, so it is raised as question 3410 instead.

## What was run

- The boot test on main `e351e486`: "BOOT CHECKS: 0 failed".
- The walk test on Low held to 2 threads: passed, the worst frame 186.5 ms and 2 frames over 100 ms.
  The 166 ms frame was the HUD working out material advice, which pull request 569 has since fixed.
- The whole smoke test in one process (not split into CI's 4 shards): 8,090 checks passed and 4 failed.
  CI runs the steps as 4 shards, and each shard passes, so none of the 4 shows in CI.
  Each failure was then bisected by running groups of steps together.
- Probes in a scratch copy (not committed): the authority ticked for 6 game minutes on a fresh world, printing every chunk it changed; the load-time drain switched off by an environment variable.

## Findings, worst first

1. **The character creator keeps the mouse captured, so no new world can be started (high; already being fixed).**
   `scripts/ui/character_creator.gd`: the creator opens while the mouse is captured for play, so its buttons can't be clicked.
   Open pull request 571 fixes it; it should merge before the next playtest.
   Inferred from reading the code and that pull request, not run here.
2. **Beaver pond banks get raised water slabs in a fresh world, and every load takes them away again (medium; reproduced).**
   Ticking the authority for about 6 game minutes on a fresh world changes 9 chunks: water flow fills the open upper half of bank half blocks one level above the stream's water, beside generated beaver dams (for example at (807, 25, 226) and (400, 27, 251), stream surface 24 and 26, and at (622, 28, 630)).
   No dam was broken: these are the "raised slabs" Block reported on 2026-12-23, still made by the beaver ponds themselves.
   `WaterFlow.drain_stranded` (`scripts/gameplay/water_flow.gd:194`), which `SaveSystem.apply_snapshot` runs on every load that is not a co-op mirror (`scripts/save/save_system.gd:160`), takes them away again: the beaver pond's water was stamped after generation, so `_natural` (`water_flow.gd:269`) doesn't count it, and the patch stands above the stream's own surface.
   So a save no longer loads back exactly as it was saved (6 blocks in 3 chunks in the smoke world, 38 with the water steps run first), and the slabs come back on the next ticks.
   Verified: with the drain switched off, `test_save_load` passes after the same steps; with it on, "edited chunks restored exactly" fails.
   The drain was added for worlds played before the dam fix, but save version 50 and later refuse those saves, so it now only ever acts on worlds made since.
   Open pull request 572 (spike pass) changes `water_flow.gd` and `beaver_dams.gd`, so the fix is left to question 3410 rather than made here.
3. **Random looks only ever give stubble or a moustache (low; already being fixed).**
   `scripts/ui/character_creator.gd:174` picks `PlayerLook.BEARDS[1 + rng.randi() % 2]`, so the random button never gives a full beard.
   Open pull request 568 fixes it.
   Verified by reading.
4. **A client's look with a list or dictionary where a number belongs raises a script error on the host (low; inferred).**
   `PlayerLook.sanitize` (`scripts/player/player_look.gd:84`) passes the client's values to `int()`; a number or text is fine, but an `Array` or `Dictionary` would raise an error in the host's request.
   Only a modified client could send that, and the request then just fails, so it is not worth a change on its own; worth folding into the next edit of that file.
5. **The full smoke run in one process fails 4 checks that CI never shows (test isolation, not game bugs).**
   - "edited chunks restored exactly" (`test_save_load`): finding 2, verified.
   - "a quick save holds the same as comparing every generated entity" (`smoke_quick_save`): the step clears `ents.gen_touched` (`tests/smoke_quick_save.gd:69`), which earlier steps had filled, so its two ways of saving see different land; inferred from reading.
   - "the spinning wheel is set up as placed storage (There's something there already.)" (`smoke_cordage`): an earlier step left a placed thing on the spot the step uses; inferred from the message.
   - "co-op: the joining client's world matches the host's" (`test_coop`): passes after each shard's steps and after shards 1 and 2 together, so it needs steps from both halves of the suite; not pinned down further.
   Each step passes on its own and in its CI shard, which is what the rules ask for.
   Question 3411 asks whether to keep a full one-process run anywhere.
6. **Question numbers claimed twice by open pull requests (process).**
   Pull requests 535 (granite moor) and 554 (wildwood) both name questions 3300 to 3305 in their titles; only 554 adds `docs/questions/q3300-wildwood.md`.
   Whichever merges second must move its questions; the smoke and CI question number checks catch it at that point.

## Checked and found sound

- World height 320: `VoxelWorld.levels`, `levels_ahead`, `top_block_y`, `_raise_levels` and the chunk renderer's column checks agree, edits and loaded or received chunks raise a column's levels, and no code was found still assuming 128 blocks or packing y into 7 bits.
- Mountains (pull request 567): the fast limestone run in `WorldGenerator.fill_column` matches `Geology.rock` (chert below 2,294 of 65,536 is the same 0.035 chance from the same hash).
- Torch lighting, survival hints and recovery tips, take-up and haulers, co-op join settling, world clues, thunder, best materials, falls (reported from 2 m, harm from 3 m) and bug reports (paths, addresses, emails and names scrubbed): no bugs found.
- Every `request_*` is in `ReplicaAuthority.FORWARDED` (the smoke test checks it), no UI code uses a literal player id 1, and no `get_meta(key, null)` is left.

## Small things noted, not bugs

- `CaveCamps.stamp` and `Carvings.step` look through every site for each filled column or survival step; fine while sites are rare, worth an index like `Camps._sites_near` if they become common.
- `WorldGenerator.fill_column` makes 20 new 4 KB buffers for every column, most of them sky; reusing them would save some garbage while new land is built.
