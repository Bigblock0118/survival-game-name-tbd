# Movement feel (current design)

Part of "Current design" in `CLAUDE.md`.
This is how the game works right now: an early draft that may change.
When a branch changes this system, it updates this file in the same pull request.

- How walking and jumping feel (Block, 2026-12-28; `MoveFeel`, `scripts/player/move_feel.gd`).
  It is the moving player's own view and input: nothing is saved or sent, and the host's rules don't change.
- **Steps:** `VoxelMover.move` still lifts the body up a half block at once and reports how far (`stepped`).
  The camera stays where it was and catches up (`STEP_EASE`), trailing at most `STEP_LAG_MAX` (0.75 m) on a fast climb.
  The crosshair's ray starts at the camera, so aim follows the view while it catches up.
- **Forgiving jumps:** a jump pressed up to `BUFFER_S` (0.12 s) before landing happens on landing, and one pressed up to `COYOTE_S` (0.10 s) after walking off an edge still happens.
  A jump uses both up, so there is never a second jump in the air; holding the key jumps again on each landing, as before.
  Being thrown by a hit, or leaving foot travel (boat, ladder, water, flight), forgets the press.
- **View angle:** a sprint opens it by `FOV_SPRINT` (3 degrees), and a load that slows you closes it by up to `FOV_LOADED` (2 degrees) at the slowest.
  It is added to the field of view set in Options, which takes over cleanly when changed.
The view angle change follows Options → Accessibility → "Camera motion" ([comfort-options.md](comfort-options.md)); the step easing does not.
