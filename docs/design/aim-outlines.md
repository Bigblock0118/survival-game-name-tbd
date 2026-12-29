# Aim outlines

The lines the player draws round what the crosshair is on (`Player._draw_highlight`), cleaned up after Block found them confusing ("the outlines look bad and dont make sense", 2026-12-23; first draft on main (pull request 548)).
Rule: one outline per thing, and each colour means one thing.

- **Yellow, deepening to orange as work goes on: what a left click works on.**
  One box: the aimed cell, or the whole block when the held tool cuts whole blocks, or the aimed thing (a log, an item, an animal).
  It is turned with the thing and fits what is drawn; a tree's follows its trunk up to 5 m (Kyle, 2026-12-28; `aim-shapes.md`).
  It deepens to orange, not red, so red always means "can't".
  The faint white box round the whole block that used to stand behind an aimed cell is gone.
  Water is pale blue, as before.
- **A wild plant's box is about the plant's size, and soft** (second Stone Age playtest, 2026-12-24: a yarrow's box hid a pot set down in it and the fire pit beside it).
  It is as wide and tall as the plant's stage is drawn (`EntityManager.aim_box`; before 2026-12-28 one size a species, up to 0.8 by 0.7 m), and `EntityManager.raycast` aims at something else the look line meets within 0.9 m behind where it enters a plant's box (a pot, a fire pit, an item) instead of the plant.
  First draft on main (pull request 855).
- **The aim reaches through water to things in it** (`Player._reach_under_water`; asked for by Kyle, 2026-12-23): a plant growing in the water, an item on the bed or a fish is aimed at instead of the water's surface, as long as it is nearer than the bed.
  Holding something that works the water itself (a container to fill, a pan or a sluice) still aims at the water; open water with nothing in it is aimed at as before, so drinking by hand (hold E) is unchanged.
- **Green or red: where a right click puts the held building piece, and whether it can** (`PlaceGhost`, `Player._draw_ghost`).
  One box round the whole space the piece takes (`PlaceGhost.merged`), instead of a box round every post, rail and panel in it: a two-block door or a level beam several blocks long is one box.
  The reason it can't go is in the crosshair box's right-click line.
  A sod or dirt block gets the same box where it can be refused: aimed at an empty cell over open air it shows green, or red with the reach line (`PlaceGhost._earth`; the coordinator's pick, draft pull request 1314); earth on ground, a wall or a block shows nothing.
  Inside that box a tinted, see-through copy of the piece's own boxes (`solids`, drawn by `PlaceGhost.fill` in a second node, `Player._fill_node`) shows its real shape: a door's panel, a stair's steps, a roof's slope (asked for by Block, 2026-12-28; alpha about 0.045 and the frame lines at 22% of their strength, after he asked three times for it more translucent).
  At most 96 boxes are filled, so a long beam stays cheap; it is one extra draw call while a piece is held.
  The rafter run preview (two clicks) draws one box per block of the run, since a sloping run's single box would cover space it doesn't take.
- **No outline for a piece you can't make yet.**
  The grey, red-edged outline that holding part of a building piece's makings drew on the ground (`PlaceClues`, Block's progression aid 5) is gone, with its "Still to find" message: carrying sticks, cord or thread outlined a fence or panel wherever you looked (decided by Block, 2026-12-23, question 3110 (c)).
  The field guide and the hints still say what a piece takes.
- **Outline colours option, for colour-blind players** (`OutlineColours`; asked for by Block, 2026-12-24; Options → Accessibility → Outline colours, saved in the settings file as `accessibility/outline_colours`).
  The standard set is the colours above.
  The other sets (draft pull request 835, Block kept both, questions 83501 and 83502) use blue for "can go here" and an orange-red or a magenta for "can't", and draw a "can't" outline twice, a second box a little inside the first, so it differs in shape as well as colour.
  The work ramp and the workpiece risk colours (amber and red) follow the set.
  A new colour for an outline goes in `OutlineColours.SETS` for every set, not as a literal in `player.gd`.
- Crafting marks on a workpiece (the gold outline to keep, the aimed cell by risk, weaving and coil marks) are unchanged: see `crafting.md`.
