# Log rafts and hide boats (current design)

Part of "Current design" in `CLAUDE.md`.
This is how the game works right now: an early draft that may change.
When a branch changes this system, it updates this file in the same pull request.

Kyle asked for bigger boats (2026-12-24): "a log raft first, then a hide-covered boat that carries more and handles rougher water".
Its open choices are questions 4900 to 4907 (`docs/questions/q4900-boats-and-navigation.md`).
Both are boats like the dugout canoe (`docs/design/canoes.md`): every container item with a `boat` block in `data/items.json` is one, with its own numbers there (`Canoes.cfg(e)`), and floating, getting in and out, paddling, currents, the bow grounding, riding the waves and rolling over work the same for each.

## Seats and crew

- A boat's `seats` say how many it carries: the canoe 1, the raft 2, the hide boat 3.
- The first aboard steers ("rider") and sits at `seat_z[0]`, metres from the boat's middle toward the bow (the stern, so a negative number); the others are its "crew" and sit at the next `seat_z` in the order they got in (`Canoes.seat_pos`).
- Getting in when every seat is taken is refused ("Every seat is taken").
- The steerer moves the boat as in a canoe (W and S, A and D); the boat's middle is ahead of them by their seat, so the bow's grounding check is from the middle (`Canoes.step`).
- The crew sit where the boat carries them: their own client puts them on their seat each frame (`Player._boat_seat`), their steps don't move the boat (`Canoes.follow`), and they can't steer (`Canoes.steer` refuses).
- Holding W, a crew member paddles: their client sends `request_paddle` (forwarded in co-op) when it starts and stops, the boat's "paddling" lists them, and each paddler adds `crew_add` to the steerer's speed (`Canoes.crew_mult`).
- When the steerer gets out, the first of the crew takes the steering (and is told); stale seats of players who left are freed the same way (`Canoes._clear_stale`, through `taken` and `manned`).
- A wave that rolls the boat over throws everyone aboard into the water; the warning goes to all of them (`Canoes.roll_check`).
- With a crew aboard the boat is sent to views and clients every 0.25 m instead of every metre (`SEND_CREW_M`), since the crew's seats follow it.

## The log raft

- `Rafts` (`scripts/gameplay/rafts.gd`), numbers on the `log_raft` item's `raft` block.
- Hold rope and right-click a felled log `log_len_m` (2 to 3.5 m) long and `log_radius_m` (10 to 25 cm) thick.
  The first starts a raft where it lies, taking two poles for the cross pieces (`start_uses`) and a rope; each next log within `join_m` of an unmanned raft is lashed on beside it for a rope (`rope_per_log`).
  The log is used up into the raft: it keeps how many logs (`logs`), its shortest log's length and their mean thickness.
- Getting in is refused until it has `min_logs` (4); it takes up to `max_logs` (6), each log carrying `load_per_log_kg` (`Rafts.load_kg`, `Canoes.max_load_kg`).
- Slow (`paddle_mps` 0.9, turning 35 degrees a second), never rolls over (`tip_slope` 0), but in a rough sea the waves wash over it: from roughness `wash_from` everyone aboard gets wetter, up to `wash_wet_per_h` at the roughest (`Rafts.wash`, from `Canoes.follow`; `SeaWaves.roughness`).
- It is a hauler (Shift+E, or Hitch up in its panel, drags it slowly into the water) and is never picked up or set down from the hand; it can't be taken apart, so it gives nothing back.
- The right-click line says whether rope starts a raft on the log or lashes it on beside one (`BoatHints`).
- Drawn by `RaftMeshes` (`scripts/entities/raft_meshes.gd`): the logs side by side with bark and pale cut ends, two cross poles near the ends and rope wraps over each log, in the logs' wood colour.

## The hide boat

- Worked in steps from a pole like the pole drag sled (recipe `hide_boat` in `data/recipes.json`): ribs of willow rods lashed between gunwale poles, a keel and stringers, three red deer or boar rawhides (or two aurochs or bear rawhides) sewn over the frame, fat (or tallow) rubbed into the seams.
- The `hide_boat` item (45 kg) is set down from the hand by the water like other placed storage and, empty and unmanned, taken up again (`carry` in its boat block, `Canoes.take_up_refusal`; the open panel shows Take).
- Three seats, as fast as a canoe or a little faster (`paddle_mps` 1.7), and a wave must be about twice as steep to roll it (`tip_slope` 0.32 against the canoe's 0.15).
  Its size is its own (`length_m` 4.5, `half_beam_m` 0.65), not a log's (`Canoes.length_of`, `Canoes.aabb`).
- Upkeep (`HideBoats`, `scripts/gameplay/hide_boats.gd`, numbers on its `hide_boat` block): afloat its hides soak `soak_per_h` a game hour, and dry `dry_per_h` out of the water; the soak is brought up to date whenever it is moved, used or looked at, by where it is then (`HideBoats.update`).
  From `soft_at` its target line says the hides are softening, from `leak_at` it leaks: everyone aboard is told, and it goes at `leak_mult` of its speed (`HideBoats.leak_mult` in `Player._step_boat`).
  Right-click it on dry land with `animal_fat` or `tallow` to grease it again (soak back to 0, one used); afloat or manned it is refused.
- Drawn by `HideBoatMeshes` (`scripts/entities/hide_boat_meshes.gd`): a round-bottomed shell of greased hide with darker sewn seams and a keel line, a dark wooden gunwale, ribs inside, two thwarts and a bow that sweeps up.

## Art

- Icons `assets/textures/items/log_raft.png` and `hide_boat.png`, rendered from the two models by `tools/items/boat_icons.gd` (needs a display).
- Kyle saw the first pictures of both models beside the canoe (2026-12-24, "Looks good"); pictures in the project files under `boats/`.

## Co-op

- `request_paddle` is forwarded to the host (`ReplicaAuthority.FORWARDED`); getting out shows at once in the mirror for crew as for the steerer.
- Seats freed by a player leaving or dying go through `Canoes.get_out` as before, and the steering passes on.

## After Kyle's first try (2026-12-26)

- Shift+E at any hauler or boat drags it with no panel open, and Shift+E again lets go (`Haulers.toggle_at`, `request_drag`; Kyle: "should be hold shift and e to drag it", the panel kept him from walking).
- The hide boat paddles faster (2.4 m/s with a paddle, half that with bare hands; was 1.7 and 0.35 of it; Kyle: "very slow").
- A boat whose `boat` block has `turn_accel_dps2` swings into and out of a turn at that rate instead of all at once (hide boat 150, raft 80; the dugout canoe has none and turns as before), and the boat you steer is drawn at your own heading each frame instead of the one last sent (every 0.2 s), which made its turns jump (`EntityViews._own_boat_heading`; Kyle: turns "very snapy").

