# Walk frame-time check in CI (2026-12-21)

Asked for by Block after the lag bug check: the smoke test passed while walking froze the game for seconds, because nothing timed whole frames of the running game.
Branch `claude/walk-frame-test` (on top of `claude/load-freezes`, PR 346).

- `tests/walk_test.gd` boots `main.tscn` headless on the High preset (300 m view, not saved), stands 4 s, sprints 45 s (6.8 m/s) into land not made yet, stands 4 s, and fails on any frame over 300 ms or more than 6 frames over 100 ms (limits for a 4-core CI machine with no drawing: they catch freezes, not a lower frame rate).
  It records `FrameTimes` throughout and prints the parts of the frame with their worst frame on a failure (or with `-- --parts`).
- CI: a `walk` job in `.github/workflows/smoke-test.yml`; the `smoke` check now needs the shards and the walk.
- Checked that it catches a real freeze: with `Camps.stamp` looking through every camp again (the bug PR 337 fixed) it fails with a worst frame of 1.7 s and 138 frames over 100 ms, naming "chunk meshes"; as it is now it passes (worst 113 ms, 2 frames over 100 ms here).
- Found on the way: at 8 m/s, faster than a sprint, the player outruns the background region building and the region check makes a region in one frame (7 s on the cloud machine). The shared frame budget for background work (approved by Block) is the next step.
