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
- **Later (not decided):** overshot wheels fed by a dug race (needs a current in races), and the "kinetics and automation" line in `docs/roadmap/later-ages.md`.
