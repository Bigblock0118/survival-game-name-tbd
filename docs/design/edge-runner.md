# Edge runner mill

Automation step 3's slice 4 (Block, questions 100807 (b), 101906, 101910 and 101911, 2026-12-28; plan in [`docs/roadmap/automation.md`](../roadmap/automation.md)).
The art was shown first (`previews/automation/edge_runner_v1.png`, worn as Block chose for made things on 2026-12-29 in `edge_runner_v2.png`).
Code: `EdgeRunners` (`scripts/gameplay/edge_runners.gd`), as a `Machines` kind (`edge_runner`) with hooks in `Machines`, `Chutes` and `DriveViews`; numbers in `data/survival.json` "machines" "edge_runner".

## The machine

- Item `edge_runner` (a copper edge to hew its spindle, question 101906): an upright granite runner stone rolling round a round stone bed on a four-post frame, its arm on an upright spindle turned from a level drive shaft by a crown wheel and lantern under the bed; a two-sided hopper (clay one side, grog the other), a sweep, and a spout with a catch pot standing under it.
- Put up piece by piece where it will stand (its group in `data/hand_moves/machines.json`, Block, question 109104; in the finished model's own space: foot at the origin, shaft along x, spout toward +z, hopper toward -x): the runner pecked round first, then the frame, the bed, the spindle, shaft and crown wheel, and the hopper, sweep and catch pot.
- It is one block, its level shaft along its axis like any machine (`DriveJoins.machine_axis`), and draws `min_w` to `max_w` (40 to 600 W) only while it has a go it can do, so it runs on a wooden run (question 133403).

## What it does

- **Oak bark** (`crushes`): crushed into `crushed_bark`, one for one, by weight times `kj_per_kg`.
  Stirred into a soaking jar of water like whole bark (`SoakingJars.is_bark`), the liquor is ready in `crushed_share` (a quarter) of `steep_h` (Block, 2026-12-28, on a card: "Crushed bark steeps faster").
- **Oil seeds**: any item whose `strains_into` is `press_only` with a liquid (flax seed today) is pressed `takes` at a time into its pulp (linseed cake) and `oil_share` times the screw press's litres of oil, `press_kj` of work a pressing.
  The oil runs into its catch pot (`pan`, up to `pan_l` litres); while the pot can't take another pressing the machine stops.
  A vessel (soaking jar, tub) set down in the block in front of the spout takes the oil on as it comes (`EdgeRunners.pour`, each step), unless its lid is on.
  Right-click a container that holds liquids on it to scoop the pot out (`draw_edge_runner`).
- **Fireclay** (`mixes`): 2 clay and 1 grog make 2 fireclay, the hand recipe's measure (Block's M8 brief).
  Grog goes into its own side (`grog`, up to `grog_slot`), from the hand or a chute, so one hopper or chute line can carry both (question 101910); clay waits without grog and asks nothing of the drive.
- E takes what it made, then what waits on the bed, then the grog, then the machine; it is not taken up while oil stands in its pot.

## Entity and look

- `{"type": "machine", "kind": "edge_runner", ...Machines' fields, "grog": stack, "pan": {"item": "edge_runner", "water_l", "liquid"}}`.
- Parts in `assets/models/power_models_edge_runner.json` (from `tools/items/edge_runner_art.py`): `edge.frame`, `edge.arm` (turned about its spindle at `DriveViews.EDGE_ARM_SHARE` of the shaft's speed while it works), `edge.shaft` (turning with the drive), `edge.load.bark`, `.seed` and `.clay` on the bed, and `edge.oil` in the pot (`EdgeRunners.look`, redrawn when it changes).

## Co-op

- No new request: it is used through right-click (`PlaceUses`) and E (`request_interact`), and everything changes on the host; the entity carries all a client draws.
