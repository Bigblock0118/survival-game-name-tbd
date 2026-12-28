# Where a new world starts (current design)

Asked for by Block, 2026-12-28: "Always begin close to water, sticks, tinder and shelter materials."

The seed's first clear grass block near `WorldStart.SPAWN_HINT` is the first pick (`WorldStart.find_spawn`).
`StartSpot.choose` keeps it when everything below lies close to it, in a straight line.

| What | Within | How much |
| --- | --- | --- |
| A stream, river or pond | 35 m | any |
| Dry fallen sticks | 30 m | 8 |
| Tinder: a birch with bark, mullein, reindeer lichen or cotton grass | 30 m | 1 |
| A dead fallen log, for wood that burns through the night | 40 m | 1 |
| A hazel or willow to cut poles from | 40 m | 1 |
| Nettles, for cordage | 40 m | 1 |
| Standing trees to lop boughs from | 40 m | 8 |

When something is missing, the nearest clear grass within 48 m that has it all is taken, trying a spot every 4 m.
When no spot has it all, the one with the most is taken.
Hard stones are not on the list: `StartCobbles` lays them beside the start (pull request 1050).

- Only the start moves: what the seed generates is unchanged, so there is no save version bump.
- A saved world keeps the spawn point it was saved with, and co-op joiners start at the host's.
- It runs once, as a new world is made from the start screen (10 to 40 ms in the cloud container).
  A world run without the start screen (the boot, walk and benchmark runs) keeps the first pick, so their route doesn't move.

Measured on 25 seeds on 2026-12-28: the first pick lacked something on 10 of them, and the chosen spot lacked nothing on any, 0 to 40 m away.
