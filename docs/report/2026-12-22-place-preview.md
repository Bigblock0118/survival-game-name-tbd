# Place preview for building pieces (2026-12-22)

Step 1 of the simpler building plan (Block chose option C on question 2100; review in `docs/roadmap/building-simplification.md`).

- With a wall piece, door, shutter, post, bed or other placed shape in hand, or a roof covering aimed at a rafter, beam or roof piece, an outline shows where a right-click would put it: green when it can go, red when it can't (`PlaceGhost`, `Player._draw_ghost`).
- The crosshair box's right-click line says how it would stand ("Place the wattle panel, flush, running east to west"; "Lay thatch bundle as a hip corner"; "Lay another layer...") or the reason it can't, greyed, before the click.
  Before, it said "Place the ..." everywhere and the reason only came after the click, though the field guide said otherwise (its "Building basics" text now describes the outline).
- `Shapes.place` and `Roofs.lay` now follow read-only plans (`Shapes.plan`, `Roofs.plan_lay`) that the preview also reads, so the two can't disagree; the rules and messages are unchanged.
- Already on main from the first pull request (470): one weave makes four wattle panels (question 2103), and the review itself.

Tested: `tests/smoke_place_ghost.gd` (new step), and the walls, rooms, beams, roofs, corners, layers, double doors, stakes, weirs, haulers, early building, half steps, hints, target hints and building joins steps alone (all pass); boot test done.
