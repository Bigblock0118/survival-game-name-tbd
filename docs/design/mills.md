# Waterwheels and windmills (current design)

Part of "Current design" in `CLAUDE.md`.
This is how the game works right now: an early draft that may change.
When a branch changes this system, it updates this file in the same pull request.

- Simple mills (asked for by Block, 2026-12-21: "begin work on simple windmill and waterwheel systems", to go to main only after his playtest of the current fixes; first draft on `claude/project-thread-mcc1mf`).
  Both kinds turn a pair of `millstones` (two sandstone slabs chipped round), the machine part they share (Block, question 350), and grind what the mortar grinds into the same flour or meal: grain, acorns and dried cattail roots (`data/survival.json` "mills" `grinds`; not ochre, ore or charcoal).
  Both are copper-age machines: the waterwheel's axle and the windmill's post are hewn with a copper adze or axe, the first step of their recipes (`"edge": "metal"`; Block, question 1470).
  `Mills` (`scripts/gameplay/mills.gd`) is the helper; the authority only forwards to it through `PlaceUses`, `Interactions`, `TakeUp` and the curing pass.
- **Waterwheel mill** (`waterwheel_mill`): right-clicked onto the top of a bank, the mill house stands on that block and the wheel goes in the water on the side the player faces, in the first column out (up to `reach_blocks`, 2) at least `min_depth_m` deep, so it reaches past a bank's shallow half-block edge.
  Beside a dam's spill of at least `min_head_m` (`Dams.head_near`) it is a breastshot wheel; otherwise it needs running water flowing past it (not straight at the bank, `max_along`) and is undershot; still water is refused.
  The wheel's hub is `dip_m` below the water's top plus its radius, and the space it turns in must be clear.
  Power is `WaterPower.wheel_power_w` at the wheel's column (`width_m` paddles dipped `dip_m`; a breastshot wheel takes `share` of the water over the spill), so it follows the seasons and rain like the current.
  A plain stream gives tens of watts (about a mortar's pace, unattended), a fall below a dam a few kilowatts.
- **Post windmill** (`post_windmill`): raised on the top of open ground with clear air to the sails' tip and no tree within the sails' reach.
  Power is `Wind.sail_power_w` at the hub (`hub_m` above the ground, swept area of `sail_m` sails), so open hilltops beat woods and hollows (local wind, question 354), calm air turns nothing and a storm furls the sails.
  The body turns itself to face the wind (question 1471): `yaw` follows the wind once it has veered `turn_deg` away, and the view swings the body round slowly.
- **Grinding:** right-click a grindable stack onto a mill and as much as the hopper holds (`hopper` portions of one kind) pours in.
  A portion takes its weight times `kj_per_kg` of work (80 kJ a kilogram, faster than a hand quern, so a wheel in a plain stream clearly beats the mortar: Block, question 1472); the stones take nothing below `min_w` and at most `max_w`.
  E takes the ground stacks, then the grain left in the hopper, then the empty mill; hold E (`TakeUp`) does all of it.
  What waits in the hopper or as flour keeps spoiling like food in a mortar (`Mortars.step_food`); a stack that rots into a non-grindable item stops the grinding step and stays recoverable with E.
  The spoilage helper announces changed food stacks even if the grinder stopped or the wind was calm, so the co-op entity reflects the new stock.
  A blocked hopper refuses fresh stock until emptied and its hint gives that same reason.
  The target box (`MillHints`) shows the kind, the power at the stones (`Units.power`: W or kW, or hp in US units) and the portions an hour.
- **Cost (Block worried about frame time, 2026-12-21):** a mill is stepped only in the curing pass through `ActiveArea` (`Gathering.cure_entity`), so mills far from every player cost nothing and catch up over the hours missed when one returns (the power read at up to `max_samples` points across them).
  Reading the power (50 to 170 µs on the test machine) happens at most once per `sample_h` game hours per mill; shorter steps reuse the last reading.
  The entity is marked changed only when flour is ground or the power starts, stops or moves by `redraw_share`; `EntityViews` then only updates the turning speed (`MillViews.update`), never rebuilds the node.
- **Look (`MillViews`, `scripts/entities/mill_views.gd`):** blocky voxel parts from `tools/items/mill_art.py` (`assets/models/mill_models.json`): the water mill's house, wheel and a length of shaft for a wheel set two blocks out; the windmill's trestle (post and cross-trees), buck (the body) and sails.
  Each part is one shared mesh (`VoxelShapes.cached`, built behind the loading screen in `EntityViews.prewarm_models`); only the wheel or sails turn, turned by the graphics card (`SpinParts`, as the drive trains' parts), at a speed from the power (`spin_rad_s`, `min_spin_rad_s`), and turning parts cast no shadow.
  The items lying on the ground and their icons come from the same script (`assets/models/voxel_items_mills.json`, cell models merged by `VoxelItems`).
- **Co-op:** placing, filling and emptying go through `request_place` and `request_interact` (no new `request_*`), grinding runs only in the host's curing pass, and clients draw the replicated entity (`w` and `yaw` drive the look).
- **Driving machines:** a mill also turns the shafts, gear boxes and rope belts laid from its house or post, and the stamp mill, threshing drum and rope walk on them (`docs/design/mechanical-power.md`).
  While it grinds, the millstones take all its power and the shafts get none (Block, question 1473: "when milling it uses all power itself so a clutch is required to disconnect"; `Mills.energy_j`); a clutch thrown in right beside the mill lifts the stones out of gear, so the grain waits and all the power goes down the shaft (`DriveTrain.clutched`), and a mill with nothing in its hopper feeds the shafts anyway.
  The target box says when the stones are out of gear, or that grinding takes all the power when shafts are laid from it.
- Not yet: overshot wheels fed by a dug race (the water let into a race has no current yet, `docs/design/water-power-and-dams.md`), the saw, bellows and trip hammer (question 1473), turning a post mill by its tail pole by hand (question 1471), gearing or a choice of millstone size.
