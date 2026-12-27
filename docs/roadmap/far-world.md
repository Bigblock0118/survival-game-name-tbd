# A world that feels endless

Asked for by Block, 2026-12-26: "8km is way to small i thought we set biom changes, southern, northern etc to start at 10k? it should take hours to run and feel infinite".
Before this the map opened about 8 km each way from the start and the climate changed over about 5 km each way (Block, questions 160 and 164, 2026-12-17).
Block answered question 91000 on a card the same day: no edge, the start's climate for 10 km each way, then the change over the next 10 km (`docs/questions/q91000-far-world.md`).
Block then asked for a plan before any change ("we need a plan before we make changes", 2026-12-26), read it, and gave the go-ahead to build it on a card the same day with his band sizes (question 91005).
He then asked for it to merge with the playtest's other work ("merge it with the rest", 2026-12-26, answering a post that it waited for his look), after Kyle's trees and ocean packs (pull requests 935 and 937).

The border is the most the official Godot build holds well, about 65 km (65,536 blocks, 128 regions) each way (decided by Block, 2026-12-26, question 91001).
Block had asked for 500 km or more, then dropped it: "the update seems excessive for the minor issue i was seeing, after thinking about it the max limit of the current engine fits my climate zone distance withou extreme wasted space that the sixe i was thinking would", and "partially confusing 1k blocks with 1k km".
So the engine stays the official Godot 4.8 stable build, and a double-precision build is not planned.
The climate comes in three bands north and south of the start (decided by Block, 2026-12-26, changing his question 91000 card answer): temperate the largest, then a middle climate a bit smaller, then the extreme climate the shortest.
Each way from the start: temperate for 10,000 blocks, the middle band for the next 30,000, the extreme band for the last 25,500 or so (answered by Block on a card, 2026-12-26, question 91005).
He first described the temperate band as the largest, then asked for a "smaller initial band" and picked 10,000, so the first change is about 25 minutes' sprint from the start, as he first asked.
How the bands join, and their degrees, are as built until a playtest (question 91006).
Winter (decided by Block, 2026-12-26, question 91007): "the coldest part of winter should freeze ponds -5c +5-5 north or south befor next zone".
At the start the coldest part of winter is about -5 °C, so ponds freeze there; across the temperate band that drifts by up to 5 °C, colder to its north edge and warmer to its south edge, where ponds may not freeze.
The numbers that reach it are as built until a playtest (question 91009).
One block is 1 m: give distances to Block in blocks as well as km.

## Why the map stopped at 8 km, and why 65 km is the limit

- Godot's official 4.8 builds keep positions in single precision; its documentation calls that fine on foot only within about 8192 by 8192 m round the origin, and past that close-up things visibly shake on screen.
- A floating origin (what each screen draws kept centred on its camera) cures the shaking, with no engine change.
- The positions the game itself keeps are still single precision, and Godot's documentation gives their smallest step as 4 mm out to 65 km (its "maximum recommended single-precision range for any 3D game"), 8 mm to 131 km, 16 mm to 262 km and 31 mm beyond.
  A walking step is about 7 cm a frame, so 65 km still walks smoothly and a few hundred kilometres would not.
- Past that the choices were a double-precision build of the engine (compiled by us for both developers' PCs, CI and the exports, and a change to the "Godot 4.8 stable only" rule) or every position stored as a region and an offset; Block judged both more than this needs.

## What a player meets, each way from the start

| Distance from the start | Sprinting | North | South |
| --- | --- | --- | --- |
| 0 to 10,000 blocks (10 km) | 25 minutes | temperate, midwinter drifting from -5 °C at the start to -10 °C at the band's edge | temperate, midwinter drifting from -5 °C to 0 °C at the band's edge |
| 10,000 to 13,000 | | growing colder faster; the northern mixed forest, a belt across it (Block, question 4400) | growing warmer faster |
| about 11,200 south | 28 minutes | | the wildwood begins |
| 13,000 north | 33 minutes | the taiga begins and runs to the border (Block, question 4400) | |
| 13,000 to 40,000 | to 1 hour 40 | the middle band: the year's mean about 6 °C colder, midwinter about -13.5 °C | the middle band: about 6 °C warmer, midwinter about 3.5 °C |
| 40,000 to 43,000 | | growing colder again | growing warmer again |
| about 41,000 north | 1 hour 42 | sea ice begins | |
| 43,000 to 65,536 (the border) | to 2 hours 40 | the extreme band: about 15 °C colder | the extreme band: about 15 °C warmer |

East and west the climate does not change.

## Plan (agreed by Block, 2026-12-26; first draft on main, pull request 910)

1. **Floating origin (first draft on main, pull request 910).**
   Every world node is a child of `main`, and the game has no Godot physics, so `main` itself is moved by minus the origin when the camera strays more than 1024 m from it, in steps of 512 m, with the height left alone (`WorldOrigin`, `docs/design/world-origin.md`).
   It is a drawing setting on each player's own screen: game state, saves, co-op messages and every node's own position stay in world coordinates, a dedicated server shifts nothing, and each copy keeps its own origin (Block's worry, 2026-12-26: "moving origin is bad for co-op and would make servers pointless").
   Code that reads a `global_position` as a place in the world adds the origin back, and shaders that read world positions add the `world_origin` shader global.
   The smoke test fails on a script that uses `global_position` raw outside a short list, and on a shader that sets the camera's drawn position beside a place in the world (`tests/smoke_world_origin.gd`): the ocean pack, written before this, did both in five places (whales, the harpoon line, squid ink, the star reading, waterfall sheets), put right in this pull request's merge of main.
2. **The bigger map and the climate bands (first draft on main, pull request 910; questions 91000, 91001, 91002 and 91005 answered, 91006 as built).**
   `WorldGenerator.SPAN_REGIONS` is 128, and `latitude_deg` gives Block's three bands.
   `WorldGenerator.z_of_latitude` turns a latitude back into a place, so everything placed by climate (the wildwood, `Weather.place_lat`) takes its distance from the bands instead of its own formula.
   Rivers keep above the map floor however far south their strips' tilt runs (`RIVER_FLOOR`).
   Kyle's northern forests (pull request 743, merged in the trees pack) turned degrees into distance with `LAT_DEG_PER_KM`, which is gone: they are placed through `WorldGenerator.z_of_latitude` now, the mixed forest as a belt from about 10,000 to 13,000 blocks north and the taiga from 13,000 blocks north to the border (decided by Block, question 4400, 2026-12-26; `docs/design/taiga.md`).
   The sea follows the air, so the colder midwinter of question 91007 makes the sea at the start about 2.5 °C at its coldest, where Kyle's cold water was built with 5 (`docs/design/cold-water.md`).
   The rare tin moors still lie 2 to 7 km from the start (question 2506); more of them, placed rarely across the whole world, is decided (Block, 2026-12-27, question 91004 (b)) and not built yet.
3. **Long trips (first checks done; a memory follow-up proposed).**
   The walk test can start anywhere (`tests/walk_test.gd -- --from=X,Z`): started 50,000 blocks north it makes the land, keeps the picture centred and holds its frame limits.
   A scripted trip of 8,000 blocks north from 9,000 out, across the first band edge (headless, Medium, at three times a sprint): the save afterwards is 197 KB, since a save holds only what was changed.
   The trip is `tests/long_trip.gd` (a developer tool, not run in CI): `godot --headless --path . -s res://tests/long_trip.gd -- --from=300,-9000 --dist=8000 --speed=20 --north`, and its lines are in `docs/report/2026-12-26-far-world.md`.
   Memory is the finding: the game's own memory grew from about 1,715 MB to 2,276 MB over 7,350 blocks, about 76 MB for every 1,000 blocks of new land, and none of it comes back until the world is loaded again.
   That is how main behaves today (`docs/roadmap/memory-release.md`, whose step 5, the baseline copy of generated entities, is not built; the chunk dictionary's packed columns are kept as well), but a map this size makes it matter: a straight run to the border would add about 5 GB.
   Decided, not built: let a region far behind every player go whole (its packed columns and its baseline slice written to the save folder or packed, taken back when someone returns), as its own pull request (decided by Block, 2026-12-26, question 91008: build it next, in its own thread, after pull request 910).
   Not checked yet: co-op with players far apart, and maps far out.
