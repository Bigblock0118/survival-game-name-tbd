# Water lifter (noria)

Automation slice 7 (Block, questions 100807, 101906, 101907 and 101914, 2026-12-28; plan in [`docs/roadmap/automation.md`](../roadmap/automation.md)).
The spec and art were shown first (`previews/automation/noria_v1.png`), and Block chose "Build it as planned" on a card (2027-01-01): driven from a shaft, it lifts real water two blocks into a dug channel or pit and drains a flooded pit; turning by the current it stands in is not part of it.
Code: `Norias` (`scripts/gameplay/norias.gd`), as a `Machines` kind (`noria`) with hooks in `Machines` (`ITEMS`, `kind_name`, `demand`, `step`, `plan_at`, `aabb_of`, `describe`) and `DriveViews`, drawn by `NoriaViews`; numbers in `data/survival.json` "machines" "noria".

## The machine

- Item `noria`, "Water lifter" (a bronze drive shaft for its axle, so it comes with bronze, question 101906): a wheel about 3.4 m across of two plank rims and spokes with twelve fired clay pots lashed between them, on an axle in bronze bearings on an A-frame on each bank, and a planked catch box under its top with a trough carried out over one bank to a spout.
- Put up piece by piece where it will stand (its group in `data/hand_moves/machines.json`; in the finished model's own space: the banks' top at y 0, the axle along x, the spout toward +x): the sills and A-frames, the axle with its bearings and hub, the rims and spokes, the pots and lashings, and the catch box and trough.
- **Where it stands** (`Norias.plan_at`): over a straight channel or stream one block wide whose water lies no more than `dip_m` (1.25 m) and at least half a block under the banks, with banks at the same height on both sides and the channel open over the water for three blocks along it (`rise_m` of air).
  Aim at a bank beside it, at the air over it at the banks' height, or at its bed through the water.
  The axle lies across the channel at a drive shaft's height on the banks, so a shaft on either bank along the axle joins its end like any machine's (`DriveJoins`).
  The spout lies over the far bank, `spout_blocks` (2) out from the wheel along the axle; C turns it to the player's bank (`BuildFlip`, site `flip`: the whole thing turned round, not mirrored).
- It takes nothing in: right click and chutes are refused (`takes_line`), and E takes it back up.

## The water

Water is the world's own, changed a layer of cells at a time, so it agrees with `WaterFlow` (water spreads sideways at its own level through dug ground and falls into gaps below, with no end to it: a cell left dry beside a wet one at its height would fill from it for nothing).

- **The intake** is the top water under its pots (`Norias.intake`): the top layer of the water it stands in, followed side by side.
  Joined to the world's own water (a column whose generated water reaches that height), a channel that runs (`race_at`), a dam's pool (`Dams._pool_at`), land not filled yet, or more than `drain_cells` (512) cells of it, it never runs dry.
  Otherwise it is a pit the player's digging holds: once as much has been lifted as its top layer holds (125 litres a cell), that layer goes (`dn_l` counts toward it), and when the water falls below the pots' reach it stops with "no water under its pots".
- **The spout** fills the dug ground under it (`Norias.spout_layer`): water falls from the spout through air over ground nobody dug to the bottom of the dug ground under it (at most `fall_cells`), and the open cells at that level joined side by side (the same ground `WaterFlow` fills: dug at or below the generated surface) are its next layer.
  Once a whole layer's worth is lifted (`up_l`) every cell of it turns to water at once.
  It rises no higher than `lift_m` (2 m) over the intake's water.
  It waits, asking nothing of the drive, with nowhere to pour (no dug ground under the spout), ground under the spout higher than it can lift, the water there already as high as it lifts, or a layer wider than `layer_cells` (512).
- **No loop:** water it lifts is dug water (`VoxelWorld.water_surface` reads only the generated water), which never makes a channel run (`WaterRaces`), so it can't turn a wheel that drives it (question 101907).
  A fulling mill beside the filled channel fills its trough from it (`WaterPower.sample` reads dug water).
  Load's clean-up of stranded water (`WaterFlow.drain_stranded`) leaves a patch reaching a lifter's spout column (`Norias.spout_cols`).
- What the intake and spout look like is worked out when the world's `edit_count` changes, and kept in `Engine` metadata otherwise (`Norias.plan`), so a step costs little while nothing is dug.

## Power and pace

- It asks `min_w` to `max_w` (80 to 300 W) of its drive; below `min_w` it stalls and says it needs more.
- It lifts a litre for every `kj_per_m3` joule (1,080 kJ a cubic metre): about 1,000 litres a game hour at 300 W, 300 at a walked treadwheel's 90 W.
  It is stepped with the other machines at the curing pass's pace, never every frame.

## Entity and look

- `{"type": "machine", "kind": "noria", ...Machines' fields, "out": [x, z] (the step to the spout), "lift_l", "up_l", "dn_l", "why" (a `Norias.WAITS` key, "" while it lifts), "src" ("stream" or "pit")}`, all saved with the entity; no save version change.
- Parts in `assets/models/power_models_noria.json` (from `tools/items/noria_art.py`): `noria.frame`, `noria.wheel` (turning on its axle while it lifts, the pots rising on the side away from the trough) and `noria.water` (running along the trough and falling from the spout while it lifts; `Norias.look`, redrawn when it changes).
- The wheel turns with the shaft that drives it at its axle's far end, and a shaft turns about world +X or +Z, so one whose spout points along +X or +Z is drawn mirrored across its x and turned round (`"mirror"`, put up from the mirrored layout `noria|L`): its catch box sits on the other side, where its pots come over the top.
  The preview showed water in the rising pots; the drawn wheel turns whole, so its pots are drawn empty.

## Co-op

- No new request: it is set down and put up like the other machines, and used only through E (`request_interact`); everything changes on the host, and the entity and the world's cells carry all a client draws.
