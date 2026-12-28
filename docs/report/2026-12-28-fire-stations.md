# Stations round a fire pit are no longer lost or stuck (2026-12-28)

The second group of fixes from the outside code review Block shared ([plan](../roadmap/code-review-fixes.md)).
No save version change: the one new key (`ore` on a bloomery) is optional.

## What was wrong

- A swing of a wooden spade at a cold pit with no ash filled the pit in, and took a bloomery, forge, clay oven, furnace lining, crucible or pot on it along; only a kiln was checked for.
- A kiln could go up round a bloomery, a forge or a crucible, a clay oven round a bloomery, a forge or a crucible, and a furnace lining could be set under a kiln or an oven.
- A clay core that cracked in the firing gives no potsherds, so nothing could be handed over and the pit or kiln never emptied again.
- A bloomery whose fire died early kept its ore and could be neither emptied nor taken down, and iron short of a whole bloom vanished when it was knocked down.
- A kiln loaded with coal asked for a pot firing's worth of wood, not the hours coke takes.
- A furnace shaft that cracked apart destroyed the ore in it.

## What changed

- `FireStations` (`scripts/gameplay/fire_stations.gd`) answers what stands round a pit and what lies in it; the kiln, oven, bloomery, forge, furnace lining and wooden spade all ask it, and the box under the crosshair shows the same answer.
- A cracked core comes out as crumbs, and `Pottery.fired_stacks` returns nothing for it.
- E on a cold bloomery with an empty hearth rakes the ore back out; iron too small for a bloom comes back as roasted ore when the bloomery is knocked down, rounded down.
- `Kiln.piece_hours` gives each piece in the chamber its own hours, for the "lay more wood" check.
- The ore in a shaft that cracks falls out beside the ingots.

## Tests

`tests/smoke_fire_stations.gd`: every station and every thing in a pit against the spade and against every other station, a cracked core in the pit and the kiln, coke's hours, the small bloom, the ore raked out, and the shaft cracking.
