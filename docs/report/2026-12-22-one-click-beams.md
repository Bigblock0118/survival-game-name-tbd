# Level beams in one click (2026-12-22)

Step 4 of the simpler building plan (option C, question 2100), built as Block chose on question 2107.

- With the pitch on automatic, one right-click with a hewn beam lays a level beam to the next thing it can rest on (`Beams.plan_level`).
- Clicked on a block's side it runs out from that side, high, in the middle or low by where the side was clicked; clicked on a top it runs the way the player faces.
- It ends at the first block whose far side is a post, wall or block at its height, or, once it has crossed open space, at the first block with something under it; started on a wall top with the wall going on ahead, it runs along the top to the wall's end.
- The place preview draws it green or red before the click, and the crosshair box's right-click line says how long it is and how many timbers it takes, or why it can't go (`PlaceGhost._level_beam`).
- Spans, timbers pulled from the whole inventory and bearings are the same checks as the two-click run (`Beams._finish`, split out of `plan_to`).
- C now picks between a level beam and a rafter at 1:2, 1:1 or 2:1; a rafter is still placed with two clicks, and a rafter pole is always two clicks.
- Questions 2106 and 2107 were answered by Block; question 2108 (the corner key while C picks a roof's pitch) is new.

Tested: new checks in `tests/smoke_place_ghost.gd` (preview, line, placing, a top-to-top run, nothing ahead to rest on) and `test_beams` updated for one click.
