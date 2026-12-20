# Weaving and coil pots in the world; the crafting window removed (2026-12-20)

Built from Block's answers of 2026-12-20 to questions 781 and 782 (`docs/questions/q780-knapping-and-carving-in-the-world.md`).
Branch `claude/project-thread-wkelge`; open choices are questions 1000 to 1002 in `docs/questions/q1000-hand-work-in-the-world.md`.

## What the player sees

- **Weaving** is done where the stock lies, like knapping.
  Choosing a weave from the pick list turns the stock into a mat on the ground: warp stakes running front to back, and a strip of weft laid across for each crossing woven, over the stake or under it (red where it doesn't match the pattern).
  The row being worked is framed in gold; each crossing still to weave in it shows the pattern, a gold bar across the stake for over and a pale blue mark along it for under.
  Left click passes the weft over the aimed crossing, right click under it, one crossing per click.
  The aimed crossing is boxed in the colour it wants, dim when it can't be woven yet.
  The cloth on a loom is woven the same way, on the warp laid in front of the loom.
- **Coil pots** are built where the clay was laid.
  The pot stands there and rises coil by coil as blocky rings, as wide as each coil was laid; a coil smoothed in tapers into the one below, one that isn't sits on it as a roll with a dark seam; the clay still to use lies beside it and shrinks.
  The wall's outline stands beside the pot as a dashed gold line, on an upright plane that turns to face you.
  Aim at the next coil's height: how far out from the pot's middle you aim is how wide the coil is laid, and a ring shows it (white on the outline, amber uneven, red sagging out over the coil below).
  Left click lays the coil, right click smooths the last one in (a pale blue ring marks a coil still to smooth).
- The crosshair box for both shows progress and mistakes, "If finished now" with what moves the quality, what the aimed crossing or coil would do, and the keys.
- While a weave or a pot is highlighted in the pick list, the mat's edge or the pot's wall is drawn where it will be, as knapping shows its outline.
- **The crafting window is gone.**
  Every workpiece opens the pick list by the crosshair; taking a started weave or pot apart says "Take it apart" (everything comes back), not "Abandon it".
  Nothing in the F6 debug menu opened the window, so the pick list is now the only way in.
- The field guide's weaving, knapping, loom and pottery pages and the F1 help say how it is done in the world.

## How it works

- `HandWorkModels` (`scripts/entities/hand_work_models.gd`) holds the look and the aim for both: `weave_mesh` and `coil_mesh` (boxes and twelve-sided ring prisms, vertex coloured, tinted by the stock like `WorkpieceModels`), `cell_at` (the mat's plane, or the upright plane through the pot facing the look direction, `coil_frame`), `cell_center`, `crossing_box`, `aabb` (used by `EntityManager.aabb_of` for weaves and pots), and the highlight lines `weave_lines`, `coil_outline` and `coil_ring`.
- `EntityViews._hand_work_mesh` draws the mat or the pot and the clay lump (`lump_share`).
- The player sends one `request_craft_weave` per click (`player._work_cell`, `_do_work_cell`), with a single queued click if the last one is still being worked (`_queued_work`), plays the hands' gather motion, and draws the marks (`_weave_marks`, `_coil_marks`).
  No new `request_*`: `request_craft_weave` was already forwarded in co-op.
- `CraftInWorld.weave_target` and `coil_target` make the crosshair box; `CraftInWorld.preview` now previews weaves and pots; `RISK_AMBER` and `RISK_RED` moved there from the window.
- Removed: `scripts/ui/craft_panel.gd` (`CraftPanel`) and its `.uid`, `CraftInWorld.in_world`, and the window's grid drawing in `CraftLook` (it keeps `kind_of`).

## Tests

- New step `smoke_hand_work` (`tests/smoke_hand_work.gd`): the window is gone; the pick list and preview for a mat; aiming picks the crossing under the crosshair; the row's pattern marks; weaving a row grows the mat; the crosshair box keys; a started weave is taken apart with every reed back; the pot's preview; aiming beside the pot picks the coil width from any side and nothing above it; the outline stays beside the pot; the pot rises and the lump shrinks; the box offers smoothing; the bowl is finished coil by coil.
- `smoke_craft_look` lost its check of the window's flying chips (the window is gone); `smoke_motions` now checks that the player plays the hands' motion for a crossing or coil instead of the window's `worked` signal; `smoke_craft_world` lost its `in_world` check; the boot test checks the pick list opens, that `main` has no crafting window, and that a left click weaves the aimed crossing over and a right click under through the player's own click path.
- Local runs: full smoke 4365 passed, 0 failed (before the field guide and F1 help text changes; the steps that read them were run again and pass); boot test 0 failed.
