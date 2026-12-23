# World height 320 and mountains (asked for by Block, 2026-12-23)

Part of the plan in `ROADMAP.md`.
Record decisions, status and partly built work for this part of the plan here.

## Plan

- **Asked for by Block (2026-12-23):** "make world generate smoothly 0-320 blocks", "that is height 0-320".
  The world was 128 blocks tall (8 chunks of 16); it becomes 320 (20 chunks), and the land must still be made with no new hitches.
- **Mountains waited on this:** Block placed true mountains after a taller world (question 34; `world-gen-phase-3.md`, "Waiting on other work" in `biomes.md`).
- **How tall the land gets (decided by Block, 2026-12-23, question 3100):** mountain ranges with peaks near 200 m in some basins.
  Today's valleys, rivers, the start map and the sea stay as they are, with headroom left above the peaks for trees and building.
- **Where the mountains go (decided by Block, 2026-12-23, question 3101):** anywhere the hills are highest, near the start too, so the first map's land changes where a range rises in it.
- **What grows up there (decided by Block, 2026-12-23, question 3102):** conifers thin out to a tree line about 60 m below the peaks, alpine meadow above it, and bare rock and lying snow on the highest tops through most of the year.
- **How steep (decided by Block, 2026-12-23, question 3103):** mostly walkable in half-metre steps, with cliffs only on some faces.
- **Mountain rock (decided by Block, 2026-12-23, question 3104):** the geology already under them (folded strata, granite cores, faults) carries on upward, so ore and stone follow the same rules on a mountain as below.
- Two steps, each its own pull request:
  1. The 320-block ceiling, with the sky above the land costing nothing (pull request 546).
  2. Mountain ranges with peaks near 200 m (next; questions 3101 to 3104 all answered).

## Status

- **Step 1, the 320-block ceiling:** first draft on main (pull request 546).
  `VoxelWorld.SIZE_CHUNKS` is 20 chunks tall.
  Every column keeps how many of its chunks can hold anything (`VoxelWorld.levels`, guessed from the generator data before it is filled by `levels_ahead`), and the loops over a column's chunks stop there: meshing, unloading, the ground under a point, rain cover, tall grass, paint, weirs and caves.
  Measured with the walk test on a 4-core machine with no graphics card: High walking averages 15.1 ms a frame, the same as the 128-block world, with no frame over 100 ms; Low on 2 threads passes too.
  Generated land and entities are unchanged, but the world has 20 chunks a column, so the generation fingerprint changed and the save version is 49 (older saves are refused).
  Next step: mountain ranges (step 2).
- **Step 2, mountain ranges:** not started; builds on step 1 (pull request 546).
