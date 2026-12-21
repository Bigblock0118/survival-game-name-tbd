# Rope ladders, bridges and hoists

Block's answer to question 1560 (2026-12-21: rope gets haulers, pulleys, bridges and ladders); first draft.
Haulers are in [haulers](haulers.md); the rope itself in [cordage](cordage.md).
The plan and what is still to come are in `docs/roadmap/rope-works.md`; open questions 1740 to 1749.

## Rope ladders

- `rope_ladder` ("Rope ladder", 4.4 kg) is a steps recipe from rope: carve ten sticks into rungs, then knot them between two ropes.
  It reaches `ladder.length_m` (4 m) on the item.
- **Hanging it** (`RopeLadders.hang`, the ladder's `place_item` hook in `Systems`): right-click it onto the top of firm ground (solid, not loose: `VoxelDefs.is_loose`) toward an edge.
  `RopeLadders.plan` picks the edge from the player's feet toward the spot aimed at (a quarter turn), needs open air over the edge, and lets the ladder down the column beside it until it meets solid ground or runs out; a drop under `min_drop_m` (1 m) is refused, as is a second ladder on the same edge.
- The entity: `{"type": "rope_ladder", "pos": the middle of the top edge (y = the ground's top), "yaw": the way it hangs out (local +z away from the face), "len": metres down, "stack": the ladder, "by": who hung it}`.
- **Climbing** (`Climbing`, `scripts/player/climbing.gd`) is movement only, like swimming: every client runs it for its own player, with no authority request.
  `RopeLadders.at` finds a ladder whose climbing space holds the feet (`holds`: in front of the face, within `GRAB_OUT_M` out and `GRAB_SIDE_M` across, from just under the foot to the top).
  On the ground you take hold only walking toward the face (`Climbing.takes_hold`), not when standing on top beside the peg; in the air you grab it.
  While holding on there is no gravity: W climbs and S climbs down at `climb_mps` (times the carried-load slowdown), A and D shift across at `side_mps`, nothing keeps you still, and Space lets go (`let_go_push_mps` off the face, and no grabbing again for 0.4 s).
  The body is drawn to the ladder's line a body's width out; climbing up within 0.25 m of the top it is drawn over the edge instead, so you step onto the ledge; climbing down onto the ground lets you walk away.
  `Player._ladder_hold` decides each frame; `Player.climbing` says whether you hold on.
- `Climbing.refuse`: you can't take hold carrying more than `climb_max_kg` (25 kg; question 1741) or with a hauler hitched (a message, at most every 3 s).
- **Rolling it up:** E (`interact`; hold E repeats it) at the top only, with your feet within 1 m of the peg, and not while someone else is on it; the ladder goes back into the inventory (`Ownership.tell_owner` when it wasn't yours).
- Settings: `data/survival.json` "rope_works" "ladder", checked at startup by `RopeLadders.validate`.
- Look: `LadderVoxels` builds the hung ladder in voxel cubes (two ropes down the face, a rung every `rung_m` knotted at both ends, the ropes back over the edge to a peg), one mesh per half-metre of length, turned by the yaw.
  The rolled ladder's icon and ground model come from `tools/items/rope_works_art.py`.
- Target box and right-click line: `LadderHints`.
- Field guide: "Rope ladders" (`rope_works`) in the Building chapter.

## Rope bridges and hoist pulleys

Not built yet; see the roadmap file and questions 1740, 1742 and 1743.
