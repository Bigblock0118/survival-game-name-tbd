# Curing pass steps only what can change (2026-12-21)

Item 4 of the efficiency audit's follow-ups (Block, 2026-12-21: "Work on each of these").

## What changed

- `EntityManager` counts changes per 8 m bucket (`_bucket_ver`): every add, remove, change, co-op update and load bumps the buckets the entity is in; `moved` (animals walking) doesn't.
  `square_version(corner, size)` sums them over a square, so it goes up whenever anything in the square changes.
- `Gathering.steppers(a, cell)` keeps, per active-area cell, the ids the curing pass can change (`Gathering.may_step`: not trees, not animals, wild plants only once picked, items only when `item_may_change`), until the cell's version changes.
- `Gathering.cure_cell` steps only that list, then the kept animals standing in the cell (found from `typed_shared("animal")`, since walking doesn't remake the lists).
- `cure_all` forgets the lists of cells no longer near a player.

## Numbers

Measured on main 44399430 with the real game, High, after 900 frames near the spawn (4-core cloud machine, headless):

- 39 active cells, about 5,000 entities: 1,274 trees, 2,606 wild plants, 972 items nothing can change, 106 logs, 50 animals.
- Before: 21-23 ms a pass (finding the entities 8.4 ms, plants 3.1 ms, idle items 2.8 ms, the rest looking at each one).
- After: about 3 ms a pass (2.7-4.5 ms): 120 things on the lists, versions 0.5 ms, the kept-animal scan 0.4 ms.
  The pass is spread at 3 cells a frame, so a frame's share went from about 1.7 ms to about 0.2 ms.

## Checks

- New smoke step `smoke_cure_steppers`: the list is kept while nothing changes, a green stick is on it and a deadwood one isn't, a picked plant joins it and regrows, a kept goat that walked into the next cell is stepped there without remaking either list, a square's version goes up on add/change/load but not on a move, and everything left off every active cell's list comes through a day of the step unchanged.
- Smoke test (4 shards): 6,049 passed, 0 failed.
