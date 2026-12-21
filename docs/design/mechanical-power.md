# Mechanical power: shafts, gears, belts and machines (current design)

Part of "Current design" in `CLAUDE.md`.
This is how the game works right now: an early draft that may change.
When a branch changes this system, it updates this file in the same pull request.

- Asked for by Block (2026-12-21): "add mechanical systems for crafting cordage, rope, threshing and crushing with the rotational power added".
  First draft on `claude/project-thread-p1xh7i`, stacked on the mills (`docs/design/mills.md`).
  `DriveTrain` (`scripts/gameplay/drive_train.gd`) carries the power and `Machines` (`scripts/gameplay/machines.gd`) uses it; the authority only forwards to them through `PlaceUses`, `Interactions`, `TakeUp` and the curing pass, and keeps the host's network cache in `drive_nets` (not saved).
- **Pieces (Block, question 1520: shafts, gears and rope belts):** a `line_shaft` (a metre of pole hewn eight-sided on two bearing trestles), a `gear_box` (a pegged cog wheel and a lantern pinion in an open frame) and a `belt_pulley` (a grooved wheel on a short shaft), each an entity of type `drive` (kind `shaft`, `gear` or `pulley`).
  Each stands in one block cell, at the row of the ground or floor it was set on (`DriveTrain.cell_of`, rounded so a half step joins its neighbours).
  Right-click one onto the top of the ground, or a shaft onto the end of a shaft run to carry it on.
  A shaft or pulley lies toward a neighbour that can join it (the one most in line with the player's look), otherwise along the look.
  They are hewn with stone tools: wooden shafts and gears come before copper, the machines still need a copper edge (Block, question 1524).
- **The clutch (Block, question 1473: "when milling it uses all power itself so a clutch is required to disconnect"):** a `drive_clutch` (kind `clutch`) is a dog clutch: the driving half ends in a round reddish flange with four curved dogs, the sliding half is a round pale flange keyed to the driven shaft with four dogs that drop between them, slid along the shaft by a lever whose iron fork rides in its groove.
  The faces are drawn in 2.5 cm cells so they come out round (Block, 2026-12-21: "Give the clutch face a rounder surface and make it connect and disconnect clearly").
  A throw slides the pale half and swings the lever over half a second (`DriveViews.THROW_S`, `update` keeps the node); thrown out, each half turns with the run at its own end (`DriveViews._clutch_rates`: the half against a mill with its wheel), so the cut-off side visibly stops.
  It is laid like a shaft; E throws its lever (`DriveTrain.throw_clutch`; `"engaged"` on the entity, true when new) and hold E picks it up (the registry's `take_step` hook, `DriveTrain.take`).
  Thrown in, it passes power along its axis like a shaft (losing `loss_clutch`); thrown out it has no ports, so it parts the run there.
  Thrown in right beside a mill (against one of its ports, `mill_beside`), it lifts that mill's millstones out of gear (`DriveTrain.clutched`; the networks' `off` map).
  The view leans the lever and slides the pale half in among the dogs or back off them, leaving a clear gap (drawn in 5 cm cells, finer than the other pieces, so the dogs read; Block, 2026-12-21: the first version wasn't detailed enough to tell what it was doing); a throw redraws the piece.
- **Joining:** every piece has ports, the sides it passes power through: a shaft or pulley both ends of its axis, a gear box all four sides, a mill every side but its wheel's, a machine every side but a rope walk's walk.
  Two neighbours in the same row are joined when each has a port facing the other.
  A rope belt joins two pulleys whose axles lie the same way, with the run between them across the axles (in line), 1.5 to 8 m apart and clear air between, so power crosses a gap or climbs to a floor.
  Right-click a rope (or cordage) onto one pulley, then the other; it uses one for every 4 m of rope (twice the span), given back when the belt is taken off with E.
- **Networks:** a joined set is a drive network (`DriveTrain.nets`), worked out from the entities alone and kept until a drive piece, mill or machine is added or removed (`EntityManager.type_version` of `DriveTrain.NODE_TYPES`; tying or untying a belt bumps it with `bump_type`, and so does a co-op update of one).
  It was any entity anywhere (`adds_removes`), which while new land joins is about every frame; rebuilding cost 2 ms at 200 shafts and 22 ms at 1,000 (the efficiency audit, Block, question 1600).
  Building one for a run of a few pieces takes about 0.2 ms here; looking one up after that well under a microsecond.
- **Power and sharing:** a network's power is the sum of the power of the mills feeding it (`Mills.power_at`, `DriveTrain.feeds`).
  A mill grinding grain keeps all its power for its own stones (`Mills.energy_j`) and feeds the shafts nothing; a mill with nothing in its hopper, or with its stones out of gear by a clutch, feeds the shafts all of it.
  Every working machine asks for its max_w while it has a batch it can do (an idle one is out of gear).
  The power is shared in proportion to what each asks, never more than it asks.
  Each shaft passes on 99%, a gear box 96%, a pulley 99% and a belt 95% (`data/survival.json` "power"), counted along the best path from the nearest mill.
  A consumer whose share arrives below its min_w stalls, and its share goes to the others.
  A network carries no more than its weakest shaft, gear box, pulley or clutch (`carries_w` on the item, `cap_w` on the network): 3 kW for the wooden pieces, about four horsepower, so a mill below a dam's fall can give more than its shafts carry; metal pieces (`metal_carries_w`, 15 kW) are planned but not made yet (Block, question 1524: metal shafts and gears transmit more power).
  Cast copper shafts and gear boxes (`copper_shaft`, `copper_gear_box`; Block, question 1733 (b): metal sooner, in cast copper) carry `metal_carries_w`, 15 kW; they are cast from copper ingots in their recipes (5 or 4 ingots in a sand mould stage, not yet through the crucible and a mould) and drawn with copper turning parts (`shaft.copper`, `gear.cog.copper`; `DriveViews._metal`).
- **When it runs (Block worried about frame cost, 2026-12-21):** only in the curing pass near players, like the mills (`Gathering.cure_entity`): a consumer's work over a step is the power as last read for a short step, or read at up to `max_samples` points across a long catch-up (`DriveTrain.energy_j`), which also brings each mill's reading up to date.
- **Machines** (`Machines`, entity type `machine`), each the powered form of a hand job, working the same items:
  - the **stamp mill** (Block, question 1521): cams on its shaft lift three stamps shod with sandstone and drop them; it takes what the crushing stone crushes (an item's `crushes_into`), at 15 kJ a kilogram, 15 to 800 W;
  - the **saw mill** (Block, question 1473: a water-powered saw for planks): a sash saw, a crank on its shaft working a wooden sash with a copper blade up and down between two posts; it takes raw timber (`saws_into` on `billet`) and cuts each piece into 4 planks of the same wood and condition, at 40 kJ a kilogram, 30 W to 1.5 kW (`SpinParts` strokes the sash with the crank: `lift` below 0, `stroke_at`; timber waiting lies on the carriage, `saw.log`);
  - the **threshing drum** with its tossing fan (Block, question 1523): ears are threshed as on a floor (`threshes_into`, grain in the husk and straw) and the threshed grain blown clean by the fan as by winnowing (`winnows_into`, grain and chaff), so clean grain comes out; grain already threshed by hand only goes through the fan (`fan_share` of the work);
  - the **rope walk** (Block, question 1522): its jack stands at the head of a clear, level walk (4 to 24 m, ground within half a block of the jack's) and lays thread into twine and cordage into rope (`lays` in "machines"), as many at a time as the walk has 4 m lengths, plus a fixed `lay_kj` for walking the top down each time, so a longer walk wastes less; rope keeps the fibre it was made from.
  Right-click work into one (as much as its hopper holds); E takes what it made, then what waits for the fan, then the rest, then the empty machine (hold E does all of it).
- **Look (`DriveViews`, `scripts/entities/drive_views.gd`):** blocky voxel parts from `tools/items/power_art.py` (`assets/models/power_models.json`), one shared mesh per part (`VoxelShapes.cached`, built behind the loading screen); ground items and icons from the same script (`assets/models/voxel_items_power.json`).
  Only the moving part moves (the shaft, the cog, the pulley's wheel, the cams and stamps, the drum, the jack's whirls), and moving parts cast no shadow.
  The graphics card turns them and lifts the stamps (`SpinParts`, `voxel_spin.gdshader`, the `spin_time` shader global): each part keeps its axis, speed and the angle it had at a moment, and GDScript moves no node each frame (the efficiency audit, item 9, 2026-12-21: 1,000 turning parts took about 2 ms of every frame).
  A piece's speed is worked out from its network's power every half second, not every frame, and sent to its parts only when it changed; a machine's from its own `w`, which only changes the speed, never rebuilds its node.
  A belt is two strands of one shared rope mesh stretched from wheel to wheel; a laying rope walk shows three strands down its walk and the top at their end.
- **Co-op:** placing, belting, filling and emptying go through `request_place` and `request_interact` (no new `request_*`); stepping runs only in the host's curing pass; clients work out networks for the look from the replicated entities.
- **Speed (Block, question 1527: faster, so the machines clearly beat hand work even on a stream):** every machine turns from a stream wheel's 10 to 15 W and takes about a third of the first draft's work (`data/survival.json` "machines"; question 1732).
- Not yet: vertical shafts and gears between floors (belts do it now), choosing a gear ratio, slipping belts in the wet, leather belts (question 1525), the bellows and trip hammer (question 1473), the machines' field guide pictures.
