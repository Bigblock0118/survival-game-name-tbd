# Setting things down and keeping them on the ground (2026-12-20)

Asked for by Block after a playtest (2026-12-20): "ground placement of items needs work", then "being able to place/store items on the ground".
Block chose, on a card: **aimed, tidy spots, piles grow**.

## What changed

- Q (one) and Ctrl+Q (the whole stack) set the held thing down where you aim, within reach, instead of always 1 m ahead of your feet.
  Aimed at a block top it goes right there, up on a block too; aimed at a block's side it goes on the ground in front of it; aimed at a pile it joins the pile; aimed at nothing it goes 1 m ahead as before (`Player.set_down_at`).
  Dragging a stack out of the inventory sets it 1 m ahead the same way.
- Every block top has 4 spots, one per 0.5 m cell (`GroundSpots`).
  A thing set down sits in the middle of its spot, square to the way you faced.
  Like things set on the same spot join one pile, up to 4 inventory stacks (question 970); the rest starts a pile on the next free spot of the block.
  A different thing takes another spot of the same block; with all 4 taken, nothing more goes there.
- Long or wide things take 2 spots in a line (spears, poles, planks, beams, small hides) or the whole block top (big hides, doors, panels, racks), lying along the way you face.
  The spots each item takes are in `data/ground_spots.json`, measured from its ground model by `tools/ground/write_ground_spots.gd` (82 items take more than one spot).
- A pile is drawn growing: copies laid in rows across its spots, a little overlapped, each layer above one smaller, up to 3 layers and 24 copies (`EntityViews._pile_xfs`).
- E takes the pile you aim at, as much as fits, as it did for a dropped stack.
- A pile is an ordinary item entity with two more keys (`spot`, `yaw`), so pickup, settling when the ground is dug out, spoilage and curing work as before; old saves load with their items lying loose.
  Things dropped by other systems (a felled crown's sticks, butchery) still lie loose, each taking the spot it lies in.

## Tests

- New smoke step `smoke_ground_spots` (57 checks): aimed spots, piles joining and filling, a different thing on another spot, a full block, long things along the way you face, a hide covering its block, setting down on a raised block, E taking a pile, pile drawing, and that the footprint table matches the models.

## Open

- Questions 970 to 972 (pile size, food on the ground and raiders, rain on piles).
