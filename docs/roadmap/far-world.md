# A world that feels endless

Asked for by Block, 2026-12-26: "8km is way to small i thought we set biom changes, southern, northern etc to start at 10k? it should take hours to run and feel infinite".
Before this the map opened about 8 km each way from the start and the climate changed over about 5 km each way (Block, questions 160 and 164, 2026-12-17).
Block answered question 91000 on a card the same day: no edge, the start's climate for 10 km each way, then the change over the next 10 km (`docs/questions/q91000-far-world.md`).
Block then asked for a plan before any change ("we need a plan before we make changes", 2026-12-26): nothing below is built further, and nothing merges, until he agrees it.

The border is the most the official Godot build holds well, about 65 km (65,536 blocks, 128 regions) each way (decided by Block, 2026-12-26, question 91001).
Block had asked for 500 km or more, then dropped it: "the update seems excessive for the minor issue i was seeing, after thinking about it the max limit of the current engine fits my climate zone distance withou extreme wasted space that the sixe i was thinking would", and "partially confusing 1k blocks with 1k km".
So the engine stays the official Godot 4.8 stable build, and a double-precision build is not planned.
The climate comes in three bands north and south of the start (decided by Block, 2026-12-26, changing his question 91000 card answer): temperate the largest, then a middle climate a bit smaller, then the extreme climate the shortest.
How deep each band is and how they join is question 91005, open.
One block is 1 m: give distances to Block in blocks as well as km.

## Why the map stopped at 8 km, and why 65 km is the limit

- Godot's official 4.8 builds keep positions in single precision; its documentation calls that fine on foot only within about 8192 by 8192 m round the origin, and past that close-up things visibly shake on screen.
- A floating origin (what each screen draws kept centred on its camera) cures the shaking, with no engine change.
- The positions the game itself keeps are still single precision, and Godot's documentation gives their smallest step as 4 mm out to 65 km (its "maximum recommended single-precision range for any 3D game"), 8 mm to 131 km, 16 mm to 262 km and 31 mm beyond.
  A walking step is about 7 cm a frame, so 65 km still walks smoothly and a few hundred kilometres would not.
- Past that the choices were a double-precision build of the engine (compiled by us for both developers' PCs, CI and the exports, and a change to the "Godot 4.8 stable only" rule) or every position stored as a region and an offset; Block judged both more than this needs.

## Plan (nothing built further until Block agrees it)

1. **Floating origin (a first pass on branch `claude/project-thread-oz3lm8`, pull request 910, parked; only its own smoke step has been run).**
   Every world node is a child of `main`, and the game has no Godot physics, so `main` itself is moved by minus the origin when the camera strays far enough from it, in whole region steps, with the height left alone.
   It is a drawing setting on each player's own screen: game state, saves, co-op messages and every node's own position stay in world coordinates, a dedicated server shifts nothing, and each copy keeps its own origin (Block's worry, 2026-12-26: "moving origin is bad for co-op and would make servers pointless").
   Code that reads a `global_position` as a place in the world adds the origin back, and shaders that read world positions add the `world_origin` shader global.
   Next step, once Block agrees the plan: the full smoke, boot and walk tests, a walk test started far out, pictures with the game's own renderer at 50 km, and a look on Block's PC.
2. **The bigger map and the climate bands** (questions 91000 and 91001 answered, 91005 open; not started): `WorldGenerator.SPAN_REGIONS` 16 to 128, `latitude_deg` in Block's three bands (question 91005 for their depths), one shared helper that turns a latitude into a distance for everything placed by climate, rivers that keep above the map floor however far south they run, and rules written in distances (such as the rare tin moors "within the 8 km", question 2506, now question 91004) read again.
   Kyle's taiga draft (pull request 743) turns degrees into distance with its own formula and needs a small matching change.
3. **Long trips:** memory and save size on a walk of tens of kilometres, co-op with players far apart, maps far out, and the walk test far from the start.
