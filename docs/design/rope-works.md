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
  `RopeLadders.at` finds a ladder whose climbing space holds the feet (`holds`: in front of the face, within `rope_works.ladder.grab_out_m` (0.75 m) out and `grab_side_m` (0.4 m) across, from just under the foot to the top).
  On the ground you take hold only walking toward the face (`Climbing.takes_hold`), not when standing on top beside the peg; in the air you grab it.
  While holding on there is no gravity: W climbs and S climbs down at `climb_mps` (times the carried-load slowdown), A and D shift across at `side_mps`, nothing keeps you still, and Space lets go (`let_go_push_mps` off the face, and no grabbing again for 0.4 s).
  The body is drawn to the ladder's line a body's width out; climbing up within 0.25 m of the top it is drawn over the edge instead, so you step onto the ledge; climbing down onto the ground lets you walk away.
  `Player._ladder_hold` decides each frame; `Player.climbing` says whether you hold on.
- `Climbing.refuse`: you can't take hold with a hauler hitched (a message, at most every 3 s).
- Any load climbs, only slower (Block, question 1741): `Climbing.speed_factor` falls from full at `climb_easy_kg` (10 kg) carried to `climb_slowest` (0.25 of `climb_mps`) at `climb_heavy_kg` (100 kg) and beyond, far more than walking slows.
- Taking hold and letting go are told to the authority (`request_climb`, forwarded for co-op clients like sneaking; the player dict's `climbing`, cleared on the first frame after a load).
  Moving on a ladder faster than `climb_moving_mps` counts as `climb_activity` (sprint) for the meters (`Climbing.activity` in `PlayerSurvival.move_activity`; Block, question 1744).
  Other players see the `PlayerRig` "climb" stance (Block, question 1745): the body turned to the rungs (`RemotePlayers._body_yaw`), hands up on a rung and knees bent, each hand reaching with the other side's foot as the body moves up or down (`data/motions.json` stances "climb").
- **Rolling it up:** E (`interact`; hold E repeats it) at the top only, with your feet within 1 m of the peg, and not while someone else is on it; the ladder goes back into the inventory (`Ownership.tell_owner` when it wasn't yours).
- Settings: `data/survival.json` "rope_works" "ladder", checked at startup by `RopeLadders.validate`.
- Look: `LadderVoxels` builds the hung ladder in voxel cubes (two ropes down the face, a rung every `rung_m` knotted at both ends, the ropes back over the edge to a peg), one mesh per half-metre of length, turned by the yaw.
  The rolled ladder's icon and ground model come from `tools/items/rope_works_art.py`.
- **Wooden ladder** (Block, question 95101 option B, 2026-12-27): `wooden_ladder` (2 poles, 8 sticks, 2 cordage; no rope) is a ladder item with `ladder.kind` `wood`.
  `RopeLadders.is_ladder_item` is true for any item with a `ladder` block, `is_wooden` for kind `wood`, and `item_of(e)` reads which one a hung ladder is from its stack.
  Everything else (hanging, climbing, taking up) is shared; the wooden ladder has its own model (`LadderVoxels._build_wood`: square pole rails, pegged rungs) and target-box words.
- Target box and right-click line: `LadderHints`.
- Field guide: "Rope ladders, bridges and hoists" (`rope_works`) in the Building chapter.

## Rope bridges

Block's answers to questions 1742 (posts or trees at the ends) and 1743 (built in place from carried rope and slats), 2026-12-21.
Each end takes two anchors side by side with the deck running between them, after Block's preview markup showed a single post standing in the way of the deck (2026-12-21).

- **Anchors** (`RopeBridges.anchor_at`): a wooden post or pole upright (the lowest of a stack, at its foot) or a tree (the foot of its trunk).
  `RopeBridges.partners` finds the second anchor beside the one clicked, across the line: a post in the next block either side, or a tree up to `rope_works.bridge.pair_max_m` (2.5 m) to the side and in line; each pair must leave at least 0.7 m clear to walk through.
- **Tying** (`RopeBridges.tie`, the bridge's `place_on` hook in `Systems`): right-click a rope onto an anchor in reach; the first end waits in the player dict (`bridge_from`, like the drive belt's `belt_from`); the same anchor again unties it.
  Right-click a rope onto an anchor at the other end: `RopeBridges.plan` picks the pairs whose middles line up along the blocks (no more than 0.6 m off), and `deck_plan` needs a deck between `min_span_m` (2 m) and `max_span_m` (12 m) long, one end no higher than `max_rise` (a quarter) of the span above the other, and nothing solid where the deck and the people on it go.
  It takes `ropes_per_m` ropes a metre (at least 2) and `slats_per_m` slats a metre, from the first of `slats` (planks, then poles) you carry enough of; a refusal says what it takes and what you carry.
- The deck runs from the middle of one pair to the middle of the other, level with the anchors' feet, and sags `sag_per_m` of the span in the middle (a parabola, `RopeBridges.deck_y`).
- The entity: `{"type": "rope_bridge", "pos": the middle, "a" and "b": the deck's ends, "pa" and "pb": the feet of the two anchors at each end, "sag", "slat": the slat item, "parts": the rope and slat stacks it took, "by": who built it}`.
- **Walking on it:** its solid boxes (`RopeBridges.boxes`: a 0.08 m slat every `slat_step_m` end to end, and a thin wall each side from half to full `rail_m` for the hand ropes) join the mover's colliders through the registry's `colliders` hook, so it is movement only and co-op safe like trunks.
  The hand ropes' solid walls stop `rope_works.bridge.open_ends_m` (0.5 m) short of each end, where the ropes run out to the anchors.
  The boxes are kept in `Engine` metadata by bridge id and shape, never on the entity (so never saved or sent).
- **Taking it down:** E at either end (within reach of `a` or `b`), not while someone else is on it, gives back the rope and slats it took (spilled on the ground at that end when the inventory is full).
- Settings: `data/survival.json` "rope_works" "bridge", checked at startup by `RopeBridges.validate`.
- Look: `BridgeVoxels` builds it in voxel cubes: two deck ropes, slats across them every 0.25 m (planks or poles in their colours), two hand ropes sagging half as much, ties between them every metre, and each side's ropes lashed to the anchor on that side; one mesh per shape (span, rise, sag, slat, where the four anchors stand), drawn from end `a` with the node at the middle.
- Target box and right-click line: `BridgeHints`.
- Field guide: "Rope ladders, bridges and hoists" (`rope_works`) in the Building chapter.

## Hoists

Block's answer to question 1740 (2026-12-21): a hoist with a hook; a second pulley doubles the lift, slower; ladders take light loads only.

- `pulley_block` ("Pulley block", 1.1 kg) is a steps recipe from planks: carve two cheeks, carve and groove a sheave, then peg it on a stick axle and lash a cordage strop round it.
- **Hanging it** (`Hoists.hang`, the hoist's `place_item` hook): right-click a pulley block onto the underside of something firm (a beam, a rafter, a ledge: the target's face must point down, and not loose ground) while carrying a rope.
  `Hoists.plan` lets the rope down the cell column under it to the ground, at most `rope_m` (12 m) and at least `min_drop_m` (1.5 m), and refuses a second hoist in the same spot; it takes the pulley block and one rope.
- **On a pole tripod** (Block, question 1746): right-click the pulley block onto the top of the ground carrying `tripod.poles` (3) poles and a cordage lashing (`Hoists.plan_tripod`, `tripod_missing`).
  The middle is over the aimed block, or over the next block the way the player faces (`look_of`) when that is a hole, a pit or a well; the three legs stand `spread_m` (1.1 m) out on firm ground within `rise_m` (1.5 m) of the aimed ground, and the pulley hangs `apex_m` (2.6 m) above their mean height; the rope goes down the middle to the ground or the hole's floor (at most `rope_m`).
  The entity keeps `"tripod": {"feet", "parts"}` (the poles and lashing, given back with the pulley and rope when it is taken down); `HoistVoxels` draws the three legs (a shared 1 m pole mesh, stretched) and the lashing.
- The entity: `{"type": "hoist", "pos": where the pulley hangs, "bottom": the ground under the hook, "hook": the height the load's foot is at, "blocks": the pulley block stacks (one or two), "rope", "goods": the stacks on the hook, "log": a slung log (kept as a hauler keeps one), "by"}`.
- **Loading** (`use_on`, right-click with the hook in reach): held goods go on the hook, the whole stack, up to `hook_stacks` (4) stacks and the lift limit; a pulley block instead becomes the second pulley.
  **E at the hook** (`interact`): takes the last stack off, unhooks a slung log (at the bottom it lies where it hung, higher up it is swung in and laid down where you stand, along the edge), slings a log lying within `log_reach_m` of the hook when it is down, and with nothing on it and nothing to sling takes the hoist down (pulley blocks and rope back).
- **Hauling** (the `work` hooks: hold the left mouse button on the rope, like the press's crank): each pull (`pull_s`, 0.4 s) moves the hook `haul_mps` (0.5 m/s) over a pull up, or down while sneaking, between the ground and `HOOK_DROP` (1 m) under the pulley.
  One pulley lifts `lift_kg` (50 kg); with two (a block and tackle) it lifts `tackle_mult` (2) times that at 1/`tackle_mult` the speed.
  Each pull is paced like a swing (`GameAuthority._rate_ok`) and counts as work for the meters, so hauling tires you (Block, question 1747).
  More than it lifts stays down; hanging on more than it lifts is refused.
  Any load climbs a ladder, but a heavy one crawls (question 1741): hoisting is the quick way up.
- Settings: `data/survival.json` "rope_works" "hoist", checked at startup by `Hoists.validate`.
- Unhooking goods or dismantling the hoist returns what fits and drops the exact remainder at the player’s feet; mixed bundles preserve their species and condition tally.
- Look: `HoistVoxels`: the pulley block on its strop, the rope's fall to the hook (two falls and a lower block for a tackle) and its free end to the ground, the hook, and a sack for goods or the slung log.
  The pulley, hook, load and a 1 m length of rope are shared meshes; hauling only moves the hook node and stretches the rope nodes (`restyle`), and a new load redraws it (`redraw`).
  The pulley block's icon and ground model come from `tools/items/rope_works_art.py`.
- Target box and right-click line: `HoistHints`.
- Field guide: "Rope ladders, bridges and hoists" (`rope_works`).
