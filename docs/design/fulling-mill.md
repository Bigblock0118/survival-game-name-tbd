# Fulling mill

Automation slice 6 (Block, questions 100807 (b), 101906 and 101913, 2026-12-28; plan in [`docs/roadmap/automation.md`](../roadmap/automation.md)).
The spec and art were shown first (`previews/automation/fulling_v1.png`), and Block chose "Build it, water only" on a card (2026-12-30): no lump of clay as fuller's earth, only wool cloth, water and power.
Code: `FullingMills` (`scripts/gameplay/fulling_mills.gd`), as a `Machines` kind (`fulling`) with hooks in `Machines`, `Chutes`, `PowerHints` and `DriveViews`, drawn by `FullingViews`; numbers in `data/survival.json` "machines" "fulling".

## The machine

- Item `fulling_mill` (a bronze drive shaft in its bearings, so it comes with bronze, question 101906): four posts, a beam over the back pair from which two heavy oak stocks hang on bronze pins, a curved planked trough under them with a low front wall and a spout, and the level drive shaft through the middle with two tappets for each stock.
- Put up piece by piece where it will stand (its group in `data/hand_moves/machines.json`; in the finished model's own space: foot at the origin, shaft along x, trough toward +z): the beam and posts, the trough, the two stocks hewn from a beam, the shaft with its rivets, and the spout.
- It is one block, its level shaft along its axis like any machine (`DriveJoins.machine_axis`), and draws `min_w` to `max_w` (60 to 500 W) only while it has a batch it can do, so it runs on a wooden run.

## What it does

- It takes woven cloth (`takes_item`) whose thread is wool (`fibre`) only, by hand or from a chute (`FullingMills.is_wool`, `refuse`); cloth of nettle or willow bark is refused with a line saying only wool felts.
  It holds up to `hopper` lengths.
- Each batch takes `takes` (4) and makes `makes` (3) `fulled_cloth`: the cloth shrinks as it felts, so no free items.
  Fulled cloth keeps the thread's material and condition, its quality is the cloth's times `q_mult` (1.05, at most 100), and a dyed cloth keeps its dye.
  A batch takes `batch_kj` of work.
- **Water:** the trough holds `trough_l` (`water_l` on the entity).
  When water or a dug channel lies on any side of its block (`WaterPower.sample`), its surface within `below_m` under the foot and not above the rim, the trough fills by itself every step (`fed`).
  Anywhere else, right-click a container of water on it to pour in (`pour_in`, action `fill_fulling`); only water goes in.
  Each batch splashes `splash_l` out, and while less than that is left the machine stops, asks nothing of the drive and says so in the target box.
  A channel or pit a water lifter fills beside it feeds it the same way (slice 7, [`noria.md`](noria.md)).
- E takes what it made, then what waits in it, then the machine; taking it up empties its trough.

## The clothes

- `fulled_coat` (jacket), `fulled_hood` (hat) and `fulled_mittens` (gloves), sewn from fulled cloth and thread with a needle or awl (`data/recipes/fulling.json`, hand moves in `data/hand_moves/hides.json`).
- Warmer than wool cloth and a little less warm than fur when dry, they keep most of their warmth when wet (`wet_keep` 0.75 to 0.8) and the coat and hood shed rain.

## Entity and look

- `{"type": "machine", "kind": "fulling", ...Machines' fields, "water_l", "fed"}`.
- Parts in `assets/models/power_models_fulling.json` (from `tools/items/fulling_art.py`): `fulling.frame`, `fulling.shaft` (turning with the drive), `fulling.stock` (drawn twice, rocked back by `FullingViews.STOCK_ROCK` and dropped twice a turn while it works, the second a quarter turn after the first), `fulling.water`, and `fulling.cloth.woven` or `.felt` in the trough (`FullingMills.look`, redrawn when it changes).

## Co-op

- No new request: it is used through right-click (`PlaceUses`) and E (`request_interact`), and everything changes on the host; the entity carries all a client draws.
