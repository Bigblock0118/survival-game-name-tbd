# Shared frame budget for background work (2026-12-21)

Asked for by Block (approved 2026-12-21, measure first); he chose "Fill up to the frame target" from fixed 6 ms, fixed 10 ms or fill.
Branch `claude/frame-budget`, stacked on `claude/walk-frame-test`.

## Measured first

Sprint walk in the cloud (4 cores, headless, High): the background parts (new land, chunk meshes, grass, tree tiles and models, curing, clues, water, weather) averaged 10.8 ms a frame, p90 18.9, p99 40.6, worst 134, and took over 16 ms in 510 of 2,694 frames.
Their own budgets added to about 26 ms, and each took all of its share even on a slow frame.

## Built

- `scripts/world/frame_budget.gd` (`FrameBudget`): one pool a frame, the frame target less the measured rest of the frame (smoothed), 3 to 14 ms; `take(cap)`, `spend(t0)`, `take_region`, `set_urgent`.
- `main.gd` starts it once the world is up (`process_frame` begins a frame, `frame_pre_draw` ends its own time) and drops it when leaving.
- Region building and carvings, entities joining, new beaver ponds, the flow map, tree tiles and models, tall grass and snow scans take from it; their old budgets stay as caps.
- `GameAuthority` marks the budget urgent while a region still being made is within `keep_m` + 128 + 160 m of a player (`VoxelWorld.pending_region_m`); the region builder then gets 8 ms. `REGION_BUDGET_MS` went from 3 to 6 ms as a cap.
- Smoke step `smoke_frame_budget`.

## Result (walk test, cloud)

| Run | Before | After |
|---|---|---|
| Sprint 6.8 m/s, worst frame | 106 ms | 108 ms |
| Sprint 6.8 m/s, average | 14.5 ms | 18.5 ms |
| 8 m/s, worst while walking | 7 s (a region made in one frame) | 85 ms |

At 8 m/s one 0.9 s frame was left, when stopping right beside a region still being made; a sprint stays well clear of it.
The average rose because new land comes in faster while the frame has time to spare; on a frame already past its target (Block's High runs) background work gets the 3 ms floor, less than its old 26 ms of caps.

Open: question 903 (the frame target with no frame limit).
