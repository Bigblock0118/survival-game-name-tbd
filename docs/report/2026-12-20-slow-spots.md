# Slow spots from the bug test, and a deep scan (2026-12-20)

Asked for by Kyle (2026-12-20): "Smooth out the slow spots from the bug test: short stutters while new land loads, and long pauses on season jumps and on save and load", then "do a deep scan".
Branch `claude/project-thread-zut5u2`, from main at PR 288.
All times are from the 4-core headless test machine; a gaming PC is faster, but the ratios hold.

## What the player sees

- Loading a save (F9, or Load from the menu) on a map that has been walked over took 4.6 to 5.7 s and left a 0.3 s frame behind it; it now takes about 0.3 s.
- Saving, and so every autosave, took 0.5 to 0.8 s; it now takes about 0.24 s.
- After a season jump or any time skip on the debug menu the next frame froze for 0.8 to 1.7 s; the meters now catch up over the next frames.
- Every 6 game hours (12 minutes of play) one frame took 0.2 s at the start and more on a bigger map; it is gone.
- Walking into new land beside a lake ran at 16 ms of extra work every frame for as long as the region was being made; it is now about 3.6 ms.

## How it works

- **Load**: `GeneratedEntities.from_save` no longer makes every entity again (220,000 on the test map, each copied twice, then every view rebuilt by `entities_reset`: 4.4 of the 4.6 s).
  The manager already holds this world's entities, so it compares them with the save and changes only the ones that differ, each through `put`, `remove` or `add_generated`, then emits the new `EntityManager.entities_reloaded` (`NetSync` rebases on it as on a reset).
  `from_save(..., rebuild = true)` keeps the old way for a world just made from another seed or span, and is the fallback if the manager turns out to hold something that isn't this world's.
- **Save**: the compare of every generated entity with the seed's copy runs on the worker threads while the main thread waits (`GeneratedEntities._differing`), like the chunk fill: the workers only read.
  Only the ids of entities the generator didn't make are sorted, not all of them.
- **Time skips**: `PlayerSurvival.step_all(a, budget_us)` stops at the budget and goes on next frame; the tick passes `GameAuthority.SURVIVE_BUDGET_US` (2 ms), `survive_now()` with no budget still does it at once.
- **Plant spread**: `PlantSpread.seed_plants` sorted and walked every plant on the map twice; it now asks `EntityManager.within_xz` for the plants near each player and counts stands born of spread through the new `EntityManager.made_ids` (entities the generator didn't make, indexed by type).
- **New land**: `GenPlacement._place_marsh` and `_place_pond_shallows` walked a pond's whole ring of grid points, two hashes each, for every chunk column and species that touched the pond's box; they now step straight to the points that can fall in the column, in the same order.
  The ponds around are listed once per column, not once per species.
- The F10 report gets an "autosave" part (it was counted under "sky and lighting").

## Tested

- New smoke checks: a load touches only the entities that differ and sends no reset, and making every entity again from the same save gives the same entities; a budgeted meter catch-up ends with exactly the meters of the jump at once; `made_ids` follows adds and removes.
- The generator's entities are identical before and after the marsh change: 293,112 entities over 37 regions (40,162 of them marsh and pond plants) hash the same with the old and the new code.
- Full smoke test (4 shards) and boot test.
- Deep scan (throwaway script, real main scene, `FrameTimes` breakdown of every frame over 40 ms): a whole game day standing still at 30× time had 2 frames over 40 ms (worst 43 ms); sprinting 1.36 km for 200 s had 9 (worst 120 ms); no script or engine errors.

## Left (found by the deep scan, not changed)

- `WorldGenerator.start_region` lays out a new region's water network in one frame: about 100 ms, once per region.
- A rare chunk column takes 30 to 60 ms to place (one `GenPlacement.entities_for_column` call can't be split).
- "tick: water flow, dams, mining" reaches 80 to 110 ms in single frames while sprinting into new land, and "tick: curing, fire spread, trails" 45 to 80 ms.
- A save is still 0.2 s in one frame (the compare and the write); spreading it over frames needs a way to know which entities changed.
- Shift-flying (35 m/s) still outruns the background region builder, as before.
- `-- --only=test_m3_survival` fails 7 death checks on main too (the step leans on state an earlier step leaves; it passes in its shard), so it can't be run alone as "Workflow" asks of a step.
