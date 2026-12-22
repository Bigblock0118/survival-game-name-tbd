# Low walk check red: water and dam ponds in new land (2026-12-22)

The required check "walk frame times (Low, 2 threads)" failed on main (`f3a2c3bd`) and on several pull requests with one frame of 400 to 740 ms.
Branch `claude/project-thread-aku296`.

## What the slow frame was

Every failure was the same frame at the same spot on the walk path, about (200, 31, 160): "tick: water flow, dams, mining" at 250 to 330 ms and "tick: curing, fire spread, trails" at 140 to 390 ms together.

Traced here frame by frame, a column 200 m ahead (about x 400) finished filling there, and `BeaverDams.stamp` laid a beaver dam in it.
The dam's blocks go into the edit log like any edit, so the next `WaterFlow.note_edits` looked at the blocks beside them, which reads the next column along, not filled yet, so it was filled on the main thread.
The dam's pond (`Dams.settle_some`) did the same as its flood spread: a 2 ms budget, but one pool step took 9 to 24 ms filling the columns it reached.
A fill on the main thread takes 5 to 20 ms here, and on CI's slow two-thread machine it can first wait for fill workers sitting behind a background region's workers, which is the half-second wait the stutter pass already warned about.

## Fix

- `WaterFlow`: a block whose look would read a column not filled yet (`unfilled_near`: its own column and the four beside it) is queued without looking, and when it is due `step` starts that column on the worker threads (`VoxelWorld.prefill_start`, once its region is made and no other fill is in flight) and looks at the block on a later frame.
  `fill` looks at every block again when it is due, as before, so a queued block where water can't reach is simply dropped.
  `wet_cells` now asks the generator's data (map edge, generated height) before it reads the block, which answers most blocks above the ground without reading their column.
- `Dams`: with a budget of 0 or more (the game), `flood` stops where it reaches a column not filled yet and names it (`need`); the pool step, new pool or dam check then changes nothing and waits in its place, and `_fill_later` starts those columns on the worker threads.
  The ponds come out the same and in the same order, a few frames later.
  With a budget below 0 (the smoke test's shared world, `settle_new`) it reads the land as before.
- What the water does is unchanged: the same blocks fill, the same pools rise; only the frame they happen on moves when the land beside them isn't filled yet.
- `Trails.fade`: the spread curing pass's catch-up of game trail cells starts its fills without waiting (see below).
- Smoke check in `tests/smoke_water_wait.gd` (step `smoke_water_wait`): a block beside land not filled yet is queued without filling it, waits when due while the land is filled on the worker threads, then is looked at as before; a pond's flood into land not filled yet names the column instead of filling it.

## The curing part: game trails catching up

With the water fixed, CI's Low walk still had two frames of 146 and 174 ms elsewhere on the path, both in "tick: curing, fire spread, trails".
Probed here, that was `Trails.fade` in the curing pass every 5 s: its catch-up of `FADE_SEED_CELLS` game trail cells ran `seed_some` unspread, which fills the columns the trails cross with `prefill` and waits, a round per column the trails reach (3 rounds, 40 ms on the slowed machine).
The catch-up is spread now, like tick's cell a frame: the fills start on the worker threads and the cells are laid by a later call, the same trails a moment later.
The full pass (`cure_now`: tests, time skips) still lays every cell at once.

## Numbers (4-core cloud machine, Low, 2 threads, 45 s sprint)

| Build | Water and dams at the spot | Trails part at the spot | Worst frame |
|---|---|---|---|
| `main`, machine quiet | 11 to 26 ms | 5 to 10 ms | 56 to 68 ms |
| `main`, machine slowed (two busy loops on its two cores) | 61 + 63 ms | 12 ms | 110 ms there |
| this branch, machine quiet | 1 to 7 ms | 11 ms | 61 ms |

The CI machine was not reproduced exactly here (its frame was 5 to 10 times the slowed one), so the CI runs on this branch's pull request are the real measure.

## Left

- The generated stamps (`Camps.stamp`, `BeaverDams.stamp`) still log their blocks as edits, so they still wake water flow and regrowth checks for land no player touched; changing that would change where water seeps in beside a new beaver dam, so it is left as it is.
