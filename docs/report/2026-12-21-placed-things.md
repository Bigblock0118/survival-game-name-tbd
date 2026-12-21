# One shared "something there already" list (question 1651)

Decided by Block, 2026-12-21, on a card: (a), one shared list, as its own small change after question 1650.
Branch `claude/project-thread-ns40fj-spots`, stacked on the registry moves (`claude/project-thread-ns40fj-registry`, question 1650).

## What changed

- New helper `PlacedThings` (`scripts/gameplay/placed_things.gd`): `types()` is the core placed things (fire, workpiece, woodpile, vessel, rack, mortar, storage, trap, beehive, light) and every registered system's type; `is_free(a, pos, r, skip)` and `taken(...)` ask it.
- Every set-down that had its own list now asks the shared one, keeping its own radius: mortar, compost bin, beehive, light, threshing floor and crushing stone, drying rack, woodpile, sluice, hot-stone tub (on the ground and in a stream), fire, storage, mill, juice press, shafts and gears, powered machines.
- Rope ladders, bridges and hoists set `"spot": false` in their hooks: they hang from edges, posts and beams and take no spot on the ground.
- Messages: a woodpile, sluice or fire blocked by something now says "There's something there already." like the rest (before, "There's a fire there." and the like).

## What plays differently

- Things that could stand close together before can't now, for example: a mortar or a drying rack beside a beehive, a mill beside a juice press, a fire beside a rack or a mortar, a woodpile beside a vessel, a sluice beside a tub set in the stream.
- Nothing can now stand closer than before: every old list is part of the shared one.
- Workpieces and traps keep their own rules (question 1870), and the radius stays each thing's own (question 1871).

## Checks

- `tests/smoke_placed_things.gd` (step `smoke_placed_things`): the list has the core and registered types and not the hanging rope works; a beehive (never in the mortar's own list) now blocks a mortar, and the mortar goes down once it is gone; a crushing stone can't go down on the mortar.
- All four smoke shards locally with the shared list: 0 failed.
