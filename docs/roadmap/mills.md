# Waterwheels and windmills (asked for by Block, 2026-12-21)

Part of the plan in `ROADMAP.md`.
Record decisions, status and partly built work for this part of the plan here.

Block asked (2026-12-21): "Could we begin work on simple windmill and waterwheel systems, only push them to the main build after playtest to verify the current fixes."
So the work first stayed on its own branch with a draft pull request, until Block said to put it in (below).

- **Decided earlier:** windmills are a post mill grinding grain, sharing machine parts with world generation's waterwheels (Block, question 350); the power hooks `WaterPower.wheel_power_w` and `Wind.sail_power_w` were built for them (`docs/roadmap/world-gen-phase-2.md`, `docs/roadmap/wind-and-weather-effects.md`).
  Question 350 put the post mill in the bronze age.
- **Decided:** both mills come with copper tools, not later in the bronze age: their axle and post are hewn with a copper adze or axe (Block, question 1470, 2026-12-21).
- **First draft on main (pull request 366, branch `claude/project-thread-mcc1mf`):** a waterwheel mill (a plank house on a bank, its wheel in the water beside it: undershot in a current, breastshot below a dam's spill) and a post windmill (turning on its post to face the wind), both turning a pair of sandstone millstones that grind grain, acorns and dried cattail roots into the mortar's flour and meal.
  Kept cheap per Block's frame-time worry: stepped only in the curing pass near players (catching up when they return), power read at most every few game minutes, one shared voxel mesh per part, only the wheel or sails node turning and only near the camera, no shadows from moving parts.
  How it works: `docs/design/mills.md`.
  Open questions 1471 to 1474 (`docs/questions/q1470-mills.md`).
- **Put in (Block, 2026-12-21):** "go ahead and put these in with crafting recipes to go along with them": the pull request was marked ready and merged with its recipes (millstones, waterwheel mill, post windmill), each crafted in the world.
- **Next step:** Block's answers to 1471 to 1474 and his look at the preview (`previews/mills/mills_v1.png` in the project files).
- **On main (pull request 395, branch `claude/project-thread-roeg1z`):** grinding is faster (Block, question 1472), and a grinding mill keeps all its power for its stones, so a clutch beside it is needed to send the power to machines (Block, question 1473; `docs/roadmap/mechanical-power.md`).
- **First draft on main (pull request 609; Block, 2026-12-23, material-loss audit):** guard powered and hand grinding against stock that rots while loaded, preserve it for collection, and report the blocked load in the target box; next the playtest.
- **First draft on main (pull request 1162; asked for by Block, 2026-12-28, after his playtest):** dams and trenches work however they are built: a dam closed on the dry bank fills, thin walls hold, dips fill first, a full pond spills at its dam so a wheel there gets a real share of the stream, trenches run down slopes and drain or refill a pond.
  How it works: `docs/design/water-power-and-dams.md`; numbers as built: `docs/questions/q116200-dams-and-trenches.md`.
  A dug channel still has no current: question 116203 asks Block whether that comes next.
- **Decided, not built:** water runs with a current along a channel the player digs (Block, question 116203, 2026-12-29); see "Channels with a current" below.
- **Later (not decided):** overshot wheels fed by a dug race (once races have a current), and the "kinetics and automation" line in `docs/roadmap/later-ages.md`.

## Channels with a current (Block, question 116203, 2026-12-29)

**Decided (Block, on a card): "Yes, build it next".** A channel dug off a stream or pond to lower ground runs, so a wheel or sluice can stand beside it.
**State:** planned on branch `claude/project-thread-odc8ot`; nothing is built.
**Next step:** Block approves the plan below (his rule, 2026-12-28: "approved short spec first"), then it is built in the same pull request.

The plan (Claude's proposal until Block approves it):

- **When a channel runs:** its water is joined to a stream, a pond or a dam's pool at one end, and its other end is lower: it joins lower water, or opens onto lower ground, where the water runs out and soaks away.
  A channel with a closed end, or with both ends at the same level, fills and stands still, as now.
- **How fast:** the more it falls for its length, the faster it runs, from a slow drift to about a river's pace, and it follows the seasons and rain like a stream.
  A wide or deep channel carries more water at the same fall.
- **Drops:** where the bed steps down a block or more, the water falls white there, and a waterwheel beside the drop takes the power of the fall, as it does below a dam.
- **From a dam:** a channel cut into the pond's rim lower than the dam becomes the pond's way out: the pond settles to the channel's mouth and the stream's water goes down the channel instead of over the dam.
- **Shutting it:** a block across the mouth stops the current within a few game minutes; digging it out starts it again.
- **Channels dug before this:** they start running once a block in or beside them changes.
- **What feels it:** everything that reads the current through `VoxelWorld.flow_at` or `WaterPower.sample`: the waterwheel mill, sluices, wading and swimming, canoes, floating things, fish, ice, how safe the water is to drink, the water's look and its sound.
- **The stream itself:** it keeps its level and its current however many channels are cut from it, as every river and pond has endless water today.
- **Not in it:** no new items, no sluice gate, no water running over ground nobody dug, and overshot wheels stay in the bronze age, fed from a dam's spill (questions 1474 and 101906).

How it would be built: a helper of its own beside `WaterFlow` and `Dams` that follows a channel's water after an edit in or beside it, a little each frame, and writes its current through `VoxelWorld.set_water_over` and its drops through `spills`; the host works it out, it is saved, and co-op clients mirror it as they do dams.
It comes with smoke checks, a field guide page, a first-time tip, the line under the crosshair, and in-game pictures of a running channel and its wheel.
Speeds, the longest channel and the drop's power are tuning numbers, recorded as built until a playtest.
