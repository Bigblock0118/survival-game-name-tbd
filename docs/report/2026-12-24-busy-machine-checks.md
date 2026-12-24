# Smoke checks that hold on a busy machine (2026-12-24)

Block's answer to question 3453 (a): build a tree ahead in `EntityViews._rebuild_near_trees`, and judge the heavily dug chunk remesh by its median.

## What changed

- The tree half was already on main: pull request 613 made `_rebuild_near_trees` always build the nearest tree ahead, as `_step_warm_trees` does, so the check "trees ahead of the camera are built a few a frame" can't find 300 of 300 left.
- `Benchmark.edit_test` now returns a `median` beside `avg`, `p95` and `max`.
  The F10 report's line is unchanged.
- The smoke check "worst-case (heavily dug) chunk remesh" compares the median of its 200 samples with the same 50 ms limit, and prints the average beside it.
  A few samples slowed by other work on the machine moved the average over the limit while the chunk meshed as fast as ever; the median doesn't move for a few slow samples.

## How it was tested

On a 4-core cloud machine, Godot 4.8 stable, with `--only=test_heavy_digging,smoke_low_trims`:

- Idle: remesh median 22.8 ms (average 21.3 ms); 296 of 300 trees left after the first rebuild; 68 passed, 0 failed.
- With four busy loops holding every core, twice: median 24.1 and 24.2 ms (average 27.1 and 27.2 ms); 297 and 299 of 300 trees left; 68 passed, 0 failed both times.
