# Dugout canoes (current design)

Part of "Current design" in `CLAUDE.md`.
This is how the game works right now: an early draft that may change.
When a branch changes this system, it updates this file in the same pull request.

Block decided the dugout canoe for crossing water and fishing deeper (`docs/roadmap/deferred-features.md`), and answered question 3531: it is paddled in deep water, carrying one player and a small load.
First draft built by `Canoes` (`scripts/gameplay/canoes.gd`); its numbers are the `container.boat` block of the `dugout_canoe` item in `data/items.json`.
The open choices of this first draft are questions 3560 to 3566 (`docs/questions/q3560-canoes.md`).
The log raft and the hide boat (Kyle, 2026-12-24) are boats of the same kind with more seats, in `docs/design/rafts-and-hide-boats.md`: every rule here holds for them too, with each boat's own numbers from its `boat` block (`Canoes.cfg(e)`).

## Making one

- A felled log longer than the dugout trough's `max_len_m` (3 m) and up to the canoe's own `hollow.max_len_m` (5 m), at least `hollow.min_radius_m` thick (50 cm across), is hollowed into a canoe where it lies (`Hollowing.result_of`), the same way as the trough: right-click it with an adze, a stroke at a time, or char it with a smouldering ember or a lit torch and scrape the charred wood out with a scraper, flake or knife.
- A shorter log still makes a trough; a longer one is refused until it is cut down, and a canoe-length log too thin for a canoe says so and points to the trough.
- The last stroke leaves a `storage` entity holding the `dugout_canoe` stack (its wood from the log), lying along the log (`yaw`), with the log's `length` and `radius`, and an empty grid that grows with the log (Block, question 3566 (b); first-draft numbers): `load_slots` from `load_slots_min` (6) at `length_min_m` (3 m) to `load_slots_max` (10) at `length_max_m` (5 m), in two rows, and `max_load_kg` from the boat's `load_kg` (40 kg) to `length_load_kg` (60 kg) (`Canoes.load_slots_for_length`, `load_kg_for_length`).
- A canoe saved before loads scaled has neither key and keeps the item's six slots and `load_kg` (`Canoes.load_slots`, `max_load_kg`).

## On land

- The canoe is placed storage with a small grid (the load) and a hauler (`container.haul`): "Hitch up" in its open panel drags it behind you on long traces (`Haulers.follow`), slow on rough ground.
- It is never picked up (`Canoes.take_up_refusal`, through `Haulers.take_up_refusal`), carries no lashed log (`log_max_m` 0) and isn't set down from the hand (`placeable` false).
- A dragged canoe floats as soon as the water under it is deep enough (`Canoes.rest_y` in `Haulers.follow`), and the traces drop when you wade in deep, as for every hauler.
- `Storage.settle` keeps a canoe on the water afloat instead of dropping it to the bed.

## On the water

- It floats where the water under it is at least `float_m` deep and nothing solid is where its hull rides (`Canoes.floats_at`), its hull bottom `draft_m` under the surface (`rest_y`).
- "Get in" in its open panel or hold E on the canoe (`request_board(pid, true)`, `Canoes.board`; hold E opens the panel first through `TakeUp._storage`, so a refusal leaves it open) seats the player: refused on dry land, while hitched, while someone else sits in it (it carries one), while the player pulls a hauler or holds a ladder, out of reach, or with more than its `max_load_kg` in its grid.
  The player's "boat" and the canoe's "rider" mark the seat; the panel closes and play goes on.
- Sitting, the player's own client steps the canoe (`Canoes.step`, from `Player._step_boat`), like walking, swimming and climbing: W paddles forward and S back (`back_mult`), A and D turn it `turn_dps`, the mouse looks round.
  A paddle in the selected hotbar slot paddles at `paddle_mps` (its `paddle.mult`), bare hands at `hands_mult`; a load slows it toward `loaded_mult`.
  Speed builds at `accel_mps2` and dies away at `glide_mps2`, so it glides on when you stop paddling.
  A current carries it (`drift` of `Swimming.current_at`).
  The bow leads: where it would leave water deep enough (a shallow, a bank, a bridge deck) the canoe stops, and can still turn and back off.
- The seated player's feet are `seat_m` over the hull bottom, just above the surface, so they stay dry; their eye is `eye_m` over their feet; no falls, sneaking or trails while seated.
- The authority moves the canoe with its rider (`Canoes.follow`, from `update_player_position`, sent to views and clients every metre) and turns it with them (`request_steer`, sent by the rider's client at most five times a second while turning).
  A jump of 3 m or more (a respawn, a load) leaves it behind.
- Space gets out (`Canoes.exit_spot`, then `request_board(pid, false)`): onto the first dry bank beside it that the player can stand on, tried in the look direction first, then round both sides; with no bank near, over the side into the water.
  The canoe stays where it is, afloat.
- The target box line says its length, load, and whether it is afloat, hitched or taken; E opens it ("Get in to paddle, Hitch up to drag it").

## On a river

Asked for by Kyle, 2026-12-28 (picked from a list: "River travel: the current carries your raft or canoe downstream, all the way to the sea"); first draft on main (pull request 1086).
Before it a boat with someone in it already drifted with the current and down a one block step; `RiverRuns` (`scripts/gameplay/river_runs.gd`) adds the rest, for every boat.
It reads only the current (`VoxelWorld.flow_at`), the water's surface and the generated waterfalls (`VoxelWorld.fall_feet`), so it works on any river the generator lays.

- With nobody paddling or turning, the bow swings downstream at `swing_dps`, so a boat left to drift goes down bow first.
- Where the water goes still, the current's last push dies away over `carry_s` seconds (about 7 to 10 m of glide), so a boat crosses a small pool.
  A lake drifts toward its outlet at only about 0.03 m/s (Kyle, 2026-12-28, pull request 1083): a boat glides down to that the same way, a current under `RiverRuns.SLOW` (0.2 m/s) doesn't swing the bow, and a lake still has to be paddled.
- A step down in the river is ridden down over several frames (`ease_down`), not jumped.
- Rapids are a step of `RAPID_M` (0.75 m) or more: a boat lying further across the current than `rapid_side` is rolled and throws everyone and its load into the river (Block, question 3564 (b)), with a warning when such a step is within `RAPID_LOOK_M` (10 m) while it lies that way.
  A raft is never rolled (`rapid_side` 0); rapids splash everyone in a boat that rides them out (`WASH_WET`).
- A waterfall is a drop of `FALL_M` (2.5 m) or more: it throws everyone and the load out of any boat, a raft too, and the fall to the pool is an ordinary fall into water (`FallDamage`).
  It is heard from `HEAR_M` (45 m) up the river, in time to reach the bank and drag the boat round it.
  Before, a boat jumped down a fall of up to 4 m in one frame, and hung at the lip of a higher one.
- No boat is paddled up a step higher than `CLIMB_M` (1.5 m); before, one could climb a waterfall through its falling water.
- The load (`RiverRuns.spill`) lands in the water round the boat: what floats drifts off, the rest lies on the bed; a basket or box lashed on top sinks whole. The boat floats on, empty.
- The host does the throwing (`RiverRuns.follow`, from `Canoes.follow`); a co-op client's mirror waits to be told.
- Open: questions 108601 to 108606 (`docs/questions/q108600-river-travel.md`).

## At sea, on the waves

Asked for by Kyle, 2026-12-23 ("make them rise with the waves"); first draft on main (pull request 643), with the sea's waves (`docs/design/sea.md`).
A paddled canoe rides the sea's surface as the waves stand right now: `Canoes.step` sets it on `Canoes.surface(..., true)`, the still surface plus `SeaWaves.height`, so the paddler rises on a crest and drops in a trough.
A canoe left alone is kept at the height the still surface had when it was left (`rest_y`, `settle`).
  `Canoes.sea_lift` is how far the tide and the waves have moved it since (down onto the bed where the ebb leaves too little water); its view, its aim box and the reach to it all add it, so it never stands under a wave or in the air (2026-12-26).
`Canoes.ride(world, e)` also gives the pitch and roll from the water's slope (`SeaWaves.slope`), and `EntityViews` leans the hull by them.
Away from the deep sea (fresh water, the shallows, on land, hitched up) all of it is 0.
A wave from the side can throw the paddler out (decided by Kyle, 2026-12-23: "if the waves are too big and they are sideways to them they can flip off the canoe"; it answers questions 3564 and 3802 in part).
`Canoes.roll_check`, run by the authority when the canoe follows its rider, reads the slope across the hull: past `tip_slope` (0.2 rise per metre; 0.15 before the bigger storm waves of 2026-12-26, so that bow on is still safe in a gale) the paddler is out of the canoe and in the sea, and the canoe stays afloat where it is with its load; from `roll_warn` (0.85) of that a message warns them to turn bow or stern into the waves.
With the first numbers a gale's or a thunderstorm's waves from the side do it, bow on to the same waves never does, and a calm sea never does.
In fast river water the load goes in too ("On a river", above); at sea it still stays in the canoe, against Block's answer to question 3564, and is not built yet.
Open: the numbers (3806).

## Drawing it

- `CanoeMeshes` builds the hull in the blocky voxel style (`VoxelShapes`, 5 cm cells): the log's length and thickness, bow and stern drawn in to blunt points, the bottom rising toward both ends, solid end blocks, a hollow with charred patches on its floor, in its wood's colour; one shared mesh per length, thickness and colour.
- It is eased along like a hauler (`EntityViews._animals`); the canoe you sit in is drawn right under you, not eased behind.
- Its aim box runs along its heading (`Canoes.aabb`).
- Other players see the rider in the sitting pose (`PlayerRig` "sit", from the player's "boat").
- Icons: `assets/textures/items/dugout_canoe.png` and `paddle.png`; the paddle's voxel model is "paddle" in `assets/models/voxelized.json`; all three are made by `tools/items/canoe_art.py`.

## The paddle

- `paddle` (`data/items.json`, its `paddle` block) is carved from raw timber on the carving pattern (`recipes.json` "paddle"), a long shaft and a leaf blade like the Mesolithic paddles of Star Carr and Tybrind Vig.

## Hand lines from the canoe

- Block chose a hand line for deep water, used only from a canoe (question 3565 (b)); Kyle asked for a hook and line from the canoe for cod and flounder (question 4955). First draft on branch `claude/canoe-hand-line-1798108846` (pull request 793) (`HandLines`).
- A hook line whose trap row in `data/animals.json` has `hand_line` (the bone and copper hook lines, not the gorge) held while sitting in a canoe: right-click lets it down over the side (`PlaceUses.route` asks `HandLines.wants` first), whatever is aimed at.
  On foot the same right-click still sets it as a trap.
- It takes one bait from what you carry (the trap row's bait), and refuses water under `min_depth_m` (2 m).
- The hook hangs at the bed, or `line_m` (30 m) down at most.
- The fish that take it (`HandLines.odds_at`) are the hook line's catch that live in that water (`Animals.in_waters`), are active at that hour, and keep to that depth (`FishHabits.depth_fits`); a bottom fish (flounder, crabs) only when the hook reaches the bed and the bed suits it; each at its set-line chance an hour, thinned by the fish stock (`WildStocks.scaled_odds`).
- The wait for a bite is drawn once when the line goes down: the summed chance times `mult` (12) an hour, the fish by its share.
- At the bite a tug is reported and the bait is gone; right-click within `hold_h` (0.1 game hours, about 12 real seconds) hauls it in as a carcass by the seat, else it throws the hook.
- Pulling the line up before a bite gives the bait back; so does moving `drift_m` (5 m) from where it went down, getting out, or taking another thing in hand (`HandLines.step`, each frame on the host for a player with a line down).
- The line is kept on the host in the authority's meta, not saved and not sent to clients: a client's right-click already goes to the host through `request_place`, and the messages come back as feedback.
- Not built yet: a right-click line in the target box for it, and a line drawn over the side.

## Co-op

- `request_board` and `request_steer` are forwarded to the host (`ReplicaAuthority.FORWARDED`).
- A client's mirror moves its canoe under its own player between the host's updates (`ReplicaAuthority.update_player_position`), turns it at once on `request_steer`, and clears the seat at once on getting out, so the player isn't seated again before the host's state comes back.
- A rider who leaves the game is got out first (`NetSync.leave_player` calls `Canoes.get_out`), so the canoe is left empty and afloat where it was, its target line no longer says someone sits in it, and another player can get in; the leaver comes back where they sat (Codex's review of pull request 658).
- A rider who dies is got out where the canoe is (`PlayerSurvival.die` calls `Canoes.get_out`), so the seat is free even when no client steps them out of it (a player out of a one-life world; bug check, 2026-12-24).
- A seat still held by a player who isn't in the game (an older save) is freed when someone tries to get in or hitch up (`Canoes.taken`), and clients are told at once.
