# Sea water bugs seen by Kyle on playtest-2026-12-26d

First written as notes only (2026-12-27); the cause and a fix were added on 2026-12-28, below.
Kyle played the `playtest-2026-12-26d` build on 2026-12-26 (Radeon RX 5600 XT, Quality High, flying) and sent eleven screenshots.
He asked for a write-up for Block's side instead of a fix.

## What Kyle saw

Positions are from F3, as x, height, z.
The tide was 0.28 to 0.35 m below high water in every picture, rising in some and falling in others.

1. A flat teal sheet of sea with a hard straight edge lying over sand and gravel that shows through it, while the sea farther out sits lower (no position).
2. A block of water about one block tall standing up out of the beach edge beside the sea (no position).
3. A longer strip of the same raised water blocks along the shore edge (no position).
4. A pale wedge-shaped spot on the dark sea surface ("weird water texture white spot"): about -3052.5, 18.8, -3935.8, tide 0.30 m below high water and rising.
5. A raised slab of water floating above the beach, with a dark triangle on its top and sand visible under it: -3311.7, 18.4, -4065.2, tide 0.29 m below.
6. A long straight sea surface sitting above a strip of sand, with a dark gap where the water ends, out from the shore: -3337.0, 19.8, -4109.0, tide 0.29 m below and rising.
7. From above, a very long, dead straight double wall of raised water running across the sea: -3628.9, 37.3, -4104.9, tide 0.28 m below and falling, air -9 °C.
8. From higher up, two long, parallel, straight raised walls of water far out at sea on the same bearing as 7: -3653.2, 60.4, -4107.7, tide 0.29 m below and falling.
9. "Broken river": a long, straight, raised ridge of water and blocks running out to sea where a river meets it: -4876.1, 33.7, -4054.6, tide 0.35 m below and falling.

## What it was (found 2026-12-28)

Kyle asked for the walls to be tracked down and fixed ("do all", 2026-12-28).

- **Every picture is the storm surge's water, the bug of pull request 938.**
  A surge lays whole blocks of water in a square round each player near the coast.
  Kyle flew along the coast in a storm, so squares were laid one after another and left behind him.
  Seen from the side that is the raised sheet with a straight edge and bare bed beside it (1, 6), the slab and its dark triangle (5) and the blocks on the beach (2, 3); seen from above, the edges of old squares are the long parallel walls (7, 8) and the ridge at the river mouth (9).
  The build he played, `playtest-2026-12-26d`, was cut before 938 merged.
- **The region seam was a wrong lead.**
  The walls lay along z = -4105 because that was the line Kyle flew, not because of the 512 m regions.
  The generated sea of four seeds was scanned column by column (a square 2 km across each, every second block): no sea column stands above or below the sea's level but a few sea stacks.
- **On main with 938 the walls are gone right after a flight.**
  A flight of 160 m along a coast in a forced surge, drawn with the software renderer: the squares left behind are drawn level with the sea.
- **Two things were still wrong on main, fixed in this branch** (`StormSurge`, `docs/design/storm-surge.md`).
  The drain only got the time the walks left over, and a player on the move starts a new walk every 8 m, so the water behind a flying player was never drained until they stopped.
  And the surge's water is drawn level only while a surge is "up" round some player: 30 seconds after a player had flown more than 120 m out from the coast, where the surge lifts nothing, the squares still standing behind them were drawn at their own tops again, as walls.
  Now the drain goes first each frame with a third of the surge's time, and the water counts as the surge's for as long as any of it is laid (`VoxelWorld.surge_laid`).
  A walk that is cut short also starts the next one from its first part.
- **Tests.** `tests/smoke_storm_surge.gd` has a player on the move: the water behind drains while the next walk is still going, and it still counts as the surge's with no lift round any player (both fail on main), a walk after one cut short raises the sea, and nothing is left when the storm is over.
- **Looked at on a real card:** Kyle flew along the sea in a gale in a test copy with this branch in it (2026-12-28) and saw no walls left behind.
- **Not checked:** co-op (a client still works out "up" from its own place, the limit `docs/design/storm-surge.md` already lists).
- The pale wedge (4) was not reproduced; it looks like the corner of a raised square too.

## To look at on a real card

Fly along a coast in an onshore gale, or with `StormSurge.force(1.7)`, then out to sea and look back after half a minute.
There should be no straight walls or strips, and the water behind should go down within about a minute.

## Also requested by Kyle: a fog switch on the F6 panel

Kyle asked (2026-12-26) for a switch on the F6 debug panel that turns fog off and on.
Not built; recorded here for Block's side to pick up.
