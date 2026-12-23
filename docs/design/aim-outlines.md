# Aim outlines

The lines the player draws round what the crosshair is on (`Player._draw_highlight`), cleaned up after Block found them confusing ("the outlines look bad and dont make sense", 2026-12-23; first draft on main (pull request 548)).
Rule: one outline per thing, and each colour means one thing.

- **Yellow, deepening to orange as work goes on: what a left click works on.**
  One box: the aimed cell, or the whole block when the held tool cuts whole blocks, or the aimed thing (a log, an item, an animal).
  It deepens to orange, not red, so red always means "can't".
  The faint white box round the whole block that used to stand behind an aimed cell is gone.
  Water is pale blue, as before.
- **The aim reaches through water to things in it** (`Player._reach_under_water`; asked for by Kyle, 2026-12-23): a plant growing in the water, an item on the bed or a fish is aimed at instead of the water's surface, as long as it is nearer than the bed.
  Holding something that works the water itself (a container to fill, a pan or a sluice) still aims at the water; open water with nothing in it is aimed at as before, so drinking by hand (hold E) is unchanged.
- **Green or red: where a right click puts the held building piece, and whether it can** (`PlaceGhost`, `Player._draw_ghost`).
  One box round the whole space the piece takes (`PlaceGhost.merged`), instead of a box round every post, rail and panel in it: a two-block door or a level beam several blocks long is one box.
  The reason it can't go is in the crosshair box's right-click line.
  The rafter run preview (two clicks) draws one box per block of the run, since a sloping run's single box would cover space it doesn't take.
- **No outline for a piece you can't make yet.**
  The grey, red-edged outline that holding part of a building piece's makings drew on the ground (`PlaceClues`, Block's progression aid 5) is gone, with its "Still to find" message: carrying sticks, cord or thread outlined a fence or panel wherever you looked (decided by Block, 2026-12-23, question 3110 (c)).
  The field guide and the hints still say what a piece takes.
- Crafting marks on a workpiece (the gold outline to keep, the aimed cell by risk, weaving and coil marks) are unchanged: see `crafting.md`.
