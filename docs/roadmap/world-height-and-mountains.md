# World height 320 and mountains (asked for by Block, 2026-12-23)

Part of the plan in `ROADMAP.md`.
Record decisions, status and partly built work for this part of the plan here.

## Plan

- **Asked for by Block (2026-12-23):** "make world generate smoothly 0-320 blocks", "that is height 0-320".
  The world was 128 blocks tall (8 chunks of 16); it becomes 320 (20 chunks), and the land must still be made with no new hitches.
- **Mountains waited on this:** Block placed true mountains after a taller world (question 34; `world-gen-phase-3.md`, "Waiting on other work" in `biomes.md`).
- **How tall the land gets (decided by Block, 2026-12-23, question 3220):** mountain ranges with peaks near 200 m in some basins.
  Today's valleys, rivers, the start map and the sea stay as they are, with headroom left above the peaks for trees and building.
  Question 3830: a deep sea asked for by Kyle (2026-12-23) lifts every height 64 blocks (first draft on main, pull request 952, carrying pull request 663); under the 320 ceiling that left about 36 m over the peaks, so Block raised the ceiling to 384 (below).
- **Where the mountains go (decided by Block, 2026-12-23, question 3221):** anywhere the hills are highest, near the start too, so the first map's land changes where a range rises in it.
- **What grows up there (decided by Block, 2026-12-23, question 3222):** conifers thin out to a tree line about 60 m below the peaks, alpine meadow above it, and bare rock and lying snow on the highest tops through most of the year.
- **How steep (decided by Block, 2026-12-23, question 3223):** mostly walkable in half-metre steps, with cliffs only on some faces.
- **The start keeps its lowland (decided by Block, 2026-12-23, question 3226):** no mountains within about 560 m of the start's middle, rising in by about 860 m, so the first days' land stays as it was and ranges come into sight from it.
- **Colder up high (decided by Block, 2026-12-23, question 3225):** the air cools with height for everything (players, snow and ice, food keeping, frost, sap), about 12 °C colder at the peaks than in the valleys, far more than real air cools over that height since the peaks stand for much higher mountains, so snow lies on the tops most of the year.
- **The ceiling goes up to 384 blocks (decided by Block, 2026-12-26, question 3830):** Block picked "Raise the ceiling to 384" on a card asking how much headroom the peaks should keep once Kyle's deep sea (pull request 663) lifts the land 64 blocks: about 100 m over the lifted peaks instead of about 36 m under 320.
  The higher ceiling is built on its own, from `main`, with the land, sea and peaks where they are now; whether and how the deep sea's lift uses it is Kyle's pull request.
- **Mountain rock (decided by Block, 2026-12-23, question 3224):** the geology already under them (folded strata, granite cores, faults) carries on upward, so ore and stone follow the same rules on a mountain as below.
- Three steps, each its own pull request:
  1. The 320-block ceiling, with the sky above the land costing nothing (pull request 546).
  2. Mountain ranges with peaks near 200 m (pull request 567).
  3. Lying snow on the highest tops, with the air colder higher up (pull request 579).
  Then, on its own: the 384-block ceiling (question 3830).

## Status

- **Step 1, the 320-block ceiling:** first draft on main (pull request 546).
  `VoxelWorld.SIZE_CHUNKS` is 20 chunks tall.
  Every column keeps how many of its chunks can hold anything (`VoxelWorld.levels`, guessed from the generator data before it is filled by `levels_ahead`), and the loops over a column's chunks stop there: meshing, unloading, the ground under a point, rain cover, tall grass, paint, weirs and caves.
  Measured with the walk test on a 4-core machine with no graphics card: High walking averages 15.1 ms a frame, the same as the 128-block world, with no frame over 100 ms; Low on 2 threads passes too.
  Generated land and entities are unchanged, but the world has 20 chunks a column, so the generation fingerprint changed and the save version is 50 (older saves are refused).
  Next step: mountain ranges (step 2).
- **The 384-block ceiling (question 3830):** first draft on main (pull request 903).
  `VoxelWorld.SIZE_CHUNKS` is 24 chunks tall; nothing else in the code assumed 20, since every loop over a column already stops at its `levels`.
  The land, sea and peaks are where they were; the walk test on High and on Low with 2 threads costs the same as at 320 within run-to-run noise, and peak memory is within about 15 MB (`docs/report/2026-12-26-world-height-384.md`).
  The generation fingerprint counts the new sky chunks, so the save version changed.
  Kyle's deep sea rests on it: first draft on main (pull request 952, carrying pull request 663).
- **Step 2, mountain ranges:** first draft on main (pull request 567).
  Ranges rise where the hills are highest, the start map included, to peaks of about 200 to 220 m, with crags, ledged cliff faces on some slopes, broad valleys kept round every river, stream and pond, trees thinning to a tree line at 140 m, thin meadow above it and bare rock tops from about 182 m (`Mountains`; `docs/design/world.md`).
  The land round the start stays lowland: no rise within about 560 m of its middle, full by about 860 m (decided by Block, 2026-12-23, question 3226).
  Measured on the test seed: about 65% of mountain ground rises in half-metre steps, 92% by at most a block a metre, 2% are cliff faces; walk tests from the start pass on High and on Low with 2 threads, and across a mountain top on High with no frame over 100 ms.
  Save version 51; the field guide has a "Mountains" page.
  Next step: lying snow on the tops (step 3).
- **Step 3, snowy tops:** first draft on main (pull request 579).
  The air is colder with height (`Climate.cool_c`: 0.075 °C a metre above 50 m, capped at 14 °C, so about 12 °C at a 210 m peak; `data/climate.json` "temperature"), and every temperature reader takes it: a player's air and felt warmth, shelters, caves and cellars, food spoiling (carried, on the ground, in pots, on racks, in storage, carcasses), milk souring, frost on crops, sap runs, compost, and rain turning to snow (`Weather.place` carries "cool").
  The snow and ice series hold eight height levels, 2 °C apart, worked out in the same pass (about 6% more time than one level), and `SnowView` hands them to the block and water shaders, which pick a face's level by its height; beyond the cover map round the camera every top face counts as open, so far peaks show their snow.
  On the test seed at the start's latitude the peaks have snow about 78 days of a 112-day year, the lowland about 10.
  Next step: Block's look at it in a playtest; no save or generation change.
- **A more natural look (asked for by Kyle, 2026-12-23):** "the mountains need more work maybe snow on the top sometimes", "make the look more realistic", from a screenshot of a peak drawn as stacked rings in one plain colour.
  First draft on main (pull request 661): ranges break into ridges and valleys instead of one dome, cliff ledges follow tilted rock beds with scree at their foot instead of ringing a peak, and above the tree line the slope decides between bare rock, scree and meadow (`docs/design/world.md`).
  Block's decisions stand: peaks near 200 m (on the test seed now about 213 m), the tree line, mostly walkable slopes (61% of mountain ground in half-metre steps, 89% by at most a block a metre, 2.2% cliff faces) and the snow on the tops, which already comes and goes with season and weather (step 3).
  Save version 81.
  Kyle saw the before and after pictures and said to send it as it is (2026-12-23).
  Kyle said to send it for review and looked at it on his graphics card in his test copy of all open pull requests: "looks good" (2026-12-24).
  Next step: Block's review.
- **Weathered limestone (asked for by Kyle, 2026-12-23: "add plans for new limestone"):** limestone is drawn nearly white, so lying snow and bare rock look alike on the mountains.
  First draft on main (pull request 1005): a darker, grey weathered limestone on bare mountain rock above the tree line so the snow stands out, breaking and quarrying like limestone (decided by Block, questions 3820 to 3822, `docs/questions/q3820-weathered-limestone.md`).
  The generator can now write any block state, not only the first 64 (decided by Block, question 3823, 2026-12-27; first draft on main (pull request 973)), so it and its half block go at the end of `data/blocks.json`; the block itself is not built yet.
