# Machines and automation (asked for by Block, 2026-12-28)

Part of the plan in `ROADMAP.md`.
Record decisions, status and partly built work for this part of the plan here.

Block asked (2026-12-28): "we need more machines and mechanical components to add automation".
This is the "Kinetics and automation" line in `later-ages.md`, started now.
It extends the mills (`mills.md`) and mechanical power (`mechanical-power.md`) rather than starting a second power system: every new piece joins the same drive networks (`DriveTrain`), and every new machine is a `Machines` kind that works the same items as a hand job (`docs/roadmap/feature-expansion.md`, "Mechanical power and manufacturing").

Block answered every question of this plan on cards (2026-12-28); what each answer decided is marked below.

## What is built already

- Power sources: the waterwheel mill and the post windmill (`mills.md`).
- Drive parts: wooden and cast copper line shafts, gear boxes, belt pulleys and clutches; rope or cordage belts between pulleys (`mechanical-power.md`).
- Machines: stamp mill, threshing drum with its fan, rope walk, saw mill, mill bellows, trip hammer, and the wooden and iron fans of the forge (`iron-forge.md`).
- What is missing for automation: every machine is filled by hand and emptied by hand, and nothing moves things between a store, a machine and the next machine.
  Power can't go up or down except over a belt, a wind lull stalls every machine, and there is no power away from water or wind.

## Proposed: in three steps

- **Decided:** moving things comes first, then the drive parts, then the new machines (Block, question 100801 (a), 2026-12-28).

### Step 1: moving things between stores and machines

- **Chute:** a sloping plank trough; things put in its top slide to its foot, one chute into the next.
- **Hopper:** a funnel box that holds a few stacks and lets them down into whatever stands under its spout: a machine's hopper, a chute, a basket or box.
- **Sorting gate (decided: Block, question 100804 (a), 2026-12-28):** a gate on a chute, set to one item by right-clicking that item onto it: that item goes one way, everything else the other.
- **Machine outlets:** a hopper with its back against a machine or mill, or a chute with its high end against one, takes what that machine makes and sends it on, instead of it waiting for E.
- **Belt conveyor:** a powered leather or cloth belt over wooden rollers that carries things level or up a gentle slope.
- **Bucket elevator:** a powered chain or belt of small buckets that lifts things straight up between floors.
- **Decided:** chutes and hoppers are made from planks with stone tools; the belt conveyor and bucket elevator need copper (Block, question 100803 (a), 2026-12-28).
- **Decided:** things move a batch at a time between stores, with a few items drawn sliding or riding while something is moving, not every item as its own object (Block, question 100802 (a), 2026-12-28).
- Kept cheap like the machines: moved only in the curing pass near players, a batch at a time, and caught up when a player returns.
- **Decided:** the art for all five pieces (previews/automation/moving_things_v1.png): "the art looks good" (Block, 2026-12-28).
- Built as `docs/design/chutes.md` describes: the conveyor and elevator are machine kinds on a mill's drive; the elevator lets things off two blocks up.

### Step 2: mechanical parts

- **Decided:** leather belts, upright shafts with crown gears, a flywheel and a full-bin trip all come in this step (Block, question 100806 (a), 2026-12-28).

- **Leather belts:** decided by Block (question 1525 (c)): rope belts first, leather belts later that lose less.
  (This line used to add "and carry more", which Block's answer doesn't say; built as losing less only.)
- **Upright shafts and crown gears:** power straight up or down between floors without a belt.
- **Flywheel:** a heavy wheel that carries the drive through a wind lull or gust, so it no longer stalls the machines.
  Built as a moving average of the sources' power over the last few minutes, not stored energy (`docs/design/drive-parts.md`).
- **Full-bin trip:** a weighted lever under a store that throws a clutch when the store is full and back when it is emptied, so a line stops itself instead of overflowing.
- **Treadwheel (decided: Block, question 100805 (a), 2026-12-28):** a big wheel a person walks in to turn a shaft, power where there is no stream or wind.
- **Horse whim (decided: Block, question 100805 (a), once draft animals can be tamed):** a draft animal walking a circle to turn an upright shaft, once animals can be tamed and harnessed.
- **Decided:** the art for the five drive parts (previews/automation/drive_parts_v1.png): "art looks good" (Block, 2026-12-28); the built models are drive_parts_v2.png.
- Built as `docs/design/drive-parts.md` describes; its tuning numbers are questions 101901 to 101905 (`docs/questions/q101900-drive-parts.md`).

### How machines join the drive (Block, 2026-12-28, before more machines)

- **Problem:** "none of the mechanical stuff seems to attach together" (Block, 2026-12-28, playing the forge test on build 7).
  A shaft passes power only at its ends, so a trip hammer set beside a shaft's middle got nothing and nothing said why; a machine could be drawn side-on to the shaft turning it; and machines passed power on from any side.
- **Decided: power passes only where the parts could carry it:** "the hammer physically cant transfer power through the way it was placed" (Block, 2026-12-28), so a machine takes and passes power only at the ends of its own shaft, in line.
- **Decided: a machine beside a shaft:** "a belt and pulley over one block away, b joins by itself if within a block" (Block, 2026-12-28, answering the card "Choose how a machine set beside the side of a shaft gets its power."): right beside a shaft lying the same way it joins by a short belt drawn by itself; further off it is belted from a pulley in the run to a pulley at its end, as rope belts already do.
- Set-down messages and the target box say why a piece isn't joined; machines turn their shaft to the drive beside them (`docs/design/mechanical-power.md`, "Joining").
- First draft on main (pull request 1098, smoke step `smoke_drive_joins`); its side belt loss is question 109801, as built until a playtest.

### Step 3: more machines, each the powered form of a hand job

- **Decided:** all six, in this order, after moving things and the drive parts (Block, question 100807 (a), 2026-12-28).
- **Decided:** the detailed design below, from Block's answers to Gemini's design questions (2026-12-28, questions 101906 to 101923 in `docs/questions/q101900-drive-parts.md`); the slices that build it are under "Step 3 slices".

- **Grindstone:** a turning sandstone wheel that sharpens worn tools, faster than a whetstone.
  **Decided:** sharpening stays hands-on: hold a worn tool and hold E or right-click on the turning stone; no hopper sharpening; a hand-cranked or treadle grindstone comes before mills, and a powered one on a mill's drive with copper (Block, questions 101917 and 101906).
- **Edge runner mill:** an upright stone rolling round a bed: crushes oak bark for tan liquor, presses linseed for oil and mixes clay with grog into fireclay.
  **Decided:** dry inputs go in by hopper or by hand, and mixing takes clay and grog from its own hopper slots; pressed linseed oil runs into a catch pot or vessel set at its spout, or stays in a small pan of its own to scoop out (Block, question 101911); it comes with copper (question 101906).
- **Lathe:** turns bowls, handles, shafts and pulleys from wood.
  **Decided:** first a foot-driven pole lathe (copper chisel) that crafts faster with a small quality gain on bowls, handles and shafts; later a drive pulley on it, or the heavy powered lathe, turns continuously, fed by hopper (Block, question 101912); the pole lathe with copper, the powered lathe with bronze (question 101906).
- **Fulling mill:** cam-driven hammers that beat woven wool cloth in water into thicker, warmer felted cloth.
  **Decided:** it stays wet by itself beside water or a channel, or takes water poured (or fed from a water lifter) into its trough anywhere; it makes a new fulled wool cloth item that makes warmer winter clothes (Block, question 101913); bronze (question 101906).
- **Water lifter:** a wheel of pots (noria) that lifts water into a channel or cistern.
  **Decided:** it moves real water (`WaterFlow`): from a stream or a flooded floor at its intake up to a spout over an upper channel or cistern, draining flooded blocks as it runs (Block, question 101914); lifting water always costs more than any wheel can win back from it, so no loop runs forever; it takes only from a stream or flooded sump at its intake and works in slow bucket pulses at the curing pass's rate, drying up when the power stops, so frames stay short (Block, question 101907); bronze, and a deep-mine chain pump with iron (question 101906).
- **Powered winch:** a drum on the drive that winds the hoist pulleys' rope (`rope-works.md`).
  **Decided:** a lever at the top and a pull cord hanging down the shaft, so one player can call or ride the hoist from either end (Block, question 101914); bronze (question 101906).

### Power through the ages (decided by Block, 2026-12-28)

- **Decided:** which age opens what (Block, question 101906):
  Stone: chutes, hoppers, wooden shafts, a hand or treadle grindstone.
  Copper: water and wind mills, copper drive pieces, conveyors and elevators, the powered grindstone, the edge runner and the pole lathe.
  Bronze: bronze drive pieces, the powered lathe, the fulling mill, the water lifter (noria), the powered winch and the overshot wheel.
  Iron: iron drive pieces, the deep-mine chain pump, and feeders for furnaces and kilns.
  Step 2's parts (upright shafts, crown gears, flywheel, full-bin trip, treadwheel) are wooden, made with stone tools.
- **Decided:** each tier of drive piece (wood, copper, bronze, iron) carries more power and loses less to friction per piece, and the heavier late machines need bronze or iron drives (Block, question 101919).
  The [drive tier draft](../design/drive-tiers.md) sets the caps and losses for playtesting.
- **Decided:** shafts, gears, belts and machines need no upkeep; greasing is optional (Block, question 101918): right-click tallow or linseed oil onto a drive piece to grease its whole joined run (or a machine) for a few game days, halving its friction loss until it dries back (Block, question 101920).
- **Decided:** automation reaches into fires, kilns, bloomeries and furnaces only to load and unload them: hoppers and chutes can feed fuel and charge into kilns, bloomeries, shaft furnaces and forges and take cold finished goods out; lighting, the bellows, tending the heat and hot iron stay in the player's hands (Block, questions 101921 and 101916).
- **Decided:** no new sorting pieces now: the step 1 sorting gate stays as it is, and machines with more than one input (the edge runner) and kilns and furnaces take only matching items into their own fuel and charge slots, so one shared hopper or chute line routes them; a 50/50 splitter chute only if playtests want it (Block, question 101910).
- **Decided:** the design reaches across the ages, a simple early form first and deeper upgrades later (Block, question 101908).
- **Decided:** the settled design is written up as one master design note in the vault's `notes/`, with the slices and the art previews, ready to become board tasks (Block, question 101909); the plan itself stays here.

### Step 3 slices (one pull request each, after pull request 1019)

1. **Grindstone:** hand-cranked or treadle stone-age wheel and the powered copper one; hands-on sharpening (art preview first).
   **Decided:** the art (previews/automation/grindstone_v1.png): "grindsone good" (Block, 2026-12-28).
   First draft on main (pull request 1115; `docs/design/grindstones.md`, smoke step `smoke_grindstone`); tuning numbers are questions 111501 to 111506, as built until a playtest.
2. **Big water mill (the bronze age's big build):** a dam feeds a large overshot wheel that runs the saw, the powered winch and the grindstone (asked for by Block, 2026-12-28, as one of five landmark builds across the ages; moved up to right after the grindstone).
   It takes the overshot wheel, on the bronze tier and fed from a dam's spill (question 1474 (b)), and the powered winch, the hoist's drum with its top lever and pull cord (question 101914), into one slice, since the mill needs both; the saw and the grindstone are already built.
   It runs on wooden shafts or better: no machine built so far draws more than a wooden run carries (Block, question 133403).
   **Decided: it waits for part-by-part building** (Block, 2026-12-28, on a card: "Wait for part-by-part building"), the shared way big things such as racks, boats and mills are put up part by part on the spot (`hands-on-crafting.md`, step 5, pull request 1091); the slices below don't wait for it.
   Its art agreed by Block ("looks good", 2026-12-28).
   First draft on main (pull request 1310; `docs/design/water-mill.md`, smoke step `smoke_water_mill`): the overshot wheel with its wheelhouse, flume and spill gate, and the powered winch, both put up piece by piece; tuning numbers are questions 131001 to 131006, as built until a playtest.
   The wheel stands exactly three blocks out from the spill (question 131001), so its flume always fits the outline, and its wheelhouse on its right or left as you face the dam, switched with C while the outline follows the aim.
   **Decided:** the house side "should be switchable" (Block, 2026-12-29, on question #1311); built as a mirrored layout of the same parts (pull request 1320).
3. **Drive tiers and greasing:** first draft on main (Codex's pull request 1186, carried as pull request 1334), with lower friction for copper pieces, bronze and iron shafts, gear boxes, clutches and pulleys, a machine needing bronze or iron only when its draw is more than a wooden run carries (Block, question 133403), and tallow or linseed greasing of a run.
4. **Edge runner mill:** bark to tan liquor, linseed oil into a catch pot, clay and grog into fireclay from its own slots (the first multi-input machine and its slot filtering).
   **Decided:** it crushes oak bark into a new crushed bark item that makes tan liquor in a soaking jar in a fraction of the time whole bark takes (Block, 2026-12-28, on a card: "Crushed bark steeps faster").
   Its art and build agreed by Block ("those are good", "looks good", 2026-12-30). First draft on main (pull request 1336; `docs/design/edge-runner.md`, smoke step `smoke_edge_runner`): put up piece by piece, worn as Block chose for made things; tuning numbers are questions 133601 to 133606, as built until a playtest.
5. **Lathe:** the pole lathe (copper) and the powered lathe (bronze).
   **Decided:** built as the spec and picture show: a copper pole lathe worked by hand, and a bronze powered lathe that runs alone from its rack, as its own machine rather than a pulley on the pole lathe (Block, 2026-12-30, on a card: "Build it as planned").
   First draft on main (pull request 1346; `docs/design/lathes.md`, smoke step `smoke_lathes`): both put up piece by piece; the seven turned recipes make the hand recipes' items in about 60% of the strokes, only on a lathe; tuning numbers are questions 134601 to 134606, as built until a playtest.
   Not built from the spec: a down-stroke cue on the progress bar (the treadle and pole show the stroke instead), and copper chisels are re-edged with a hammer, not at the grindstone (question 3466).
   Metalworking lathes come later in the iron age (asked for by Block, 2026-12-30; `later-ages.md`).
6. **Fulling mill:** fulled wool cloth and the warmer clothes made from it.
   **Decided:** built as the spec and picture show, with water only: no lump of clay as fuller's earth, just wool cloth, water and power (Block, 2026-12-30, on a card: "Build it, water only").
   First draft on main (pull request 1352; `docs/design/fulling-mill.md`, smoke step `smoke_fulling`): put up piece by piece; four woven wool cloth felt into three fulled cloth, its trough filled by water beside it or poured in; the fulled wool coat, hood and mittens; tuning numbers are questions 135201 to 135206, as built until a playtest.
   Block looked at its video and test build 29: "Good" (2026-12-31).
7. **Water lifter (noria):** real water lifted in pulses, no perpetual loops.
   **Decided:** built as the spec and picture show: driven from a shaft, it lifts real water two blocks into a dug channel or pit and drains a flooded pit; turning by the current it stands in is left out (Block, 2027-01-01, on a card: "Build it as planned").
   Partly built on branch `claude/project-thread-vi83i7` (pull request 1356; `docs/design/noria.md`, smoke step `smoke_noria`): put up piece by piece over a one-block channel; the spout's dug ground fills a whole layer at a time and a pit it stands in drains a layer at a time, so it agrees with `WaterFlow`; tuning numbers are questions 135601 to 135606, as built until a playtest.
   Next: the full smoke run, a video and a test build for Block's look.
8. **Deep mines flood:** groundwater seeps into deep mine workings (decided by Block, 2026-12-28: "yes deep mines"); how deep a working must be, how fast it fills, keeping it off the frame (event-driven, not ticking every cell) and what happens to mines already dug in old saves are worked out in this slice.
9. **Wells and mine air (iron age):** a dug, stone-lined well with a bucket and windlass, and air shafts so deep tunnels stay workable.
   **Decided:** both come with iron, after deep mines flood (Block, 2026-12-28, on a card: "Both with iron, after flooding").
10. **Iron tier:** feeders for kilns, bloomeries, shaft furnaces and forges (fuel and charge in, cold goods out), and the deep-mine chain pump that drains the flooded workings of slice 8.

### Where the answers meet what main has (Claude's reading, not Block's words, until Block has seen it)

- **Grindstone and whetting:** Block's question 3466 lets only bronze be whetted, and copper is re-edged with a hammer; so the grindstone regrinds ground stone axes and adzes and whets bronze and iron, faster and with less quality lost than a whetstone, and copper stays on the hammer.
- **Overshot wheel:** Block's question 1474 (b) said overshot wheels "now", fed only from a dam's spill, and it was never built; the newer answer (question 101906) puts it on the bronze tier, so it is built there, still fed from a dam's spill.
- **Drive tiers:** question 101919 gives each stronger tier more capacity and less friction, first draft on main in slice 3 (Codex's pull request 1186, carried as pull request 1334).
- **Water lifter and flooded mines:** mines do not flood today, so the noria lifts from streams, ponds and channels; Block then decided that deep mines flood (slice 8), and the iron chain pump drains them.
- **Chute-fed fires:** the feeders for kilns, bloomeries, shaft furnaces and forges come in the iron slice, as question 101906 lists them; Block then decided no feeding of kilns before iron (question 101923).
- **Fulling:** woven cloth whose yarn is wool already exists, and the fulling mill takes it; nettle and willow bark cloth don't felt, so it refuses them.
- **Treadwheel:** not in Block's list of ages; it stays a stone-age piece, as built in pull request 1019.

## Status

- Every question (100801 to 100807, `docs/questions/q100800-automation.md`) answered by Block on cards (2026-12-28).
- Step 1 (moving things): hoppers, chutes, the sorting gate, machine outlets, the belt conveyor and the bucket elevator, first draft on main (pull request 1008; `docs/design/chutes.md`, smoke step `smoke_chutes`), with their field guide page.
- Step 2 (drive parts): crown gears, upright shafts, the flywheel, the full-bin trip, the leather drive belt and the treadwheel, first draft on main (pull request 1019; `docs/design/drive-parts.md`, smoke step `smoke_drive_parts`), with their field guide page.
- Step 3 designed (Block, questions 101906 to 101923); it comes as the slices above, each its own pull request with art previews first: the grindstone is first, the big water mill waits for part-by-part building, and the horse whim waits for draft animals.
