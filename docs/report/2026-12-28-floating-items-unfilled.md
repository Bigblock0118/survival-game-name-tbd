# Floating items leave unfilled land alone (2026-12-28)

The Low walk job (2 threads) could fail on any pull request because of one slow frame in `FloatingItems.step_all` early in the walk, near (143 to 148, 96, 141 to 142), against a 300 ms limit.

- Cause: `FloatingItems._in_water` skipped an unfilled column only when the generator said it was dry. For an unfilled stream column it went on to `surface_over`, and `VoxelWorld.get_micro` then filled the column on the main thread (13 to 17 ms a column here). The look takes at least 8 items a call and checks its clock only every 8th, so a few chert nodules lying in unfilled streams ((135, 91, 364), (190, 89, 377), (332, 87, 244)) held one frame for 100 to 400 ms on a slow runner.
- Fix: an item over unfilled land is left alone, wet or dry, and found again on a later round once the land is filled. The step drops a wet item whose land has since been let go, and the drift loop stops at the edge of unfilled land.
- Checked: `tests/smoke_floating_unfilled.gd`; the Low walk on this branch shows no `FloatingItems` frame (its worst frame, 157 ms, is `tick: new land`, a separate cost).
- No save version change.
- Provenance: no art or sound.
