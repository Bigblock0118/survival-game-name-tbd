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

### Step 3: more machines, each the powered form of a hand job

- **Decided:** all six, in this order, after moving things and the drive parts (Block, question 100807 (a), 2026-12-28).

- **Grindstone:** a turning sandstone wheel that sharpens worn stone, copper, bronze and iron tools, faster than a whetstone.
- **Edge runner mill:** an upright stone rolling round a bed: crushes oak bark for tan liquor, presses linseed for oil and mixes clay with grog into fireclay.
- **Lathe:** a powered lathe (after a foot-driven pole lathe) that turns bowls, handles, shafts and pulleys from wood.
- **Fulling mill:** cam-driven hammers that beat woven wool cloth in water into thicker, warmer felted cloth.
- **Water lifter:** a wheel of pots (noria) or a chain pump that lifts water into a channel or cistern, and later drains deep mines.
- **Powered winch:** a drum on the drive that winds the hoist pulleys' rope (`rope-works.md`).

## Status

- Every question (100801 to 100807, `docs/questions/q100800-automation.md`) answered by Block on cards (2026-12-28).
- Step 1 (moving things): hoppers, chutes, the sorting gate, machine outlets, the belt conveyor and the bucket elevator, first draft on main (pull request 1008; `docs/design/chutes.md`, smoke step `smoke_chutes`), with their field guide page.
- Step 2 (drive parts): crown gears, upright shafts, the flywheel, the full-bin trip, the leather drive belt and the treadwheel, first draft on main (pull request 1019; `docs/design/drive-parts.md`, smoke step `smoke_drive_parts`), with their field guide page.
- Step 3 not started; it comes as its own pull request, with art previews first. The horse whim waits for draft animals.
