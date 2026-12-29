# Movement feel (2026-12-28)

Asked for by Block: walking and jumping should feel smooth.

- The view eases over half-block step-ups instead of snapping up.
- A jump pressed just before landing, or just after walking off an edge, now happens.
- The view angle opens 3 degrees at a sprint and closes up to 2 degrees under a heavy load.
- New helper `MoveFeel`; `VoxelMover.move` now also returns `stepped`.
- Checks in `tests/smoke_move_feel.gd`. No save version change.
