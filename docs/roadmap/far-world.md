# A world that feels endless

Asked for by Block, 2026-12-26: "8km is way to small i thought we set biom changes, southern, northern etc to start at 10k? it should take hours to run and feel infinite".
Before this the map opened about 8 km each way from the start and the climate changed over about 5 km each way (Block, questions 160 and 164, 2026-12-17).
How far the climate stays as at the start, and whether the map keeps an edge, is question 91000 (`docs/questions/q91000-far-world.md`).

## Why the map stopped at 8 km

- Godot's official 4.8 builds keep positions in single precision; its documentation calls that fine on foot only within about 8192 by 8192 m round the origin, and past that close-up things visibly shake.
- A double-precision engine build would need a custom build of the engine, which "Leave alone" rules out.
- So a bigger map keeps the drawn world centred on the camera instead: a floating origin.

## Plan

1. **Floating origin (partly built on branch `claude/project-thread-oz3lm8`, pull request 910).**
   Every world node is a child of `main`, and the game has no Godot physics, so `main` itself is moved by minus the origin when the camera strays far enough from it, in whole region steps, with the height left alone.
   Game state, saves and every node's own position stay in world coordinates; only what is drawn moves.
   Code that reads a `global_position` as a place in the world adds the origin back, and shaders that read world positions add the `world_origin` shader global (whole numbers kept apart from the fraction, so block hashes and texture coordinates stay exact far out).
   Next step: the shift itself, the call sites and shaders, and a smoke step that walks the camera far out and checks nothing in the game state moved.
2. **The bigger map and the climate distances**, once question 91000 is answered: `WorldGenerator.SPAN_REGIONS` and `latitude_deg`, rivers that keep above the map floor however far south they run, and rules written in distances (such as the rare tin moors "within the 8 km", question 2506) read again.
3. **Long trips:** memory and save size on a walk of tens of kilometres, co-op with players far apart (each copy keeps its own origin), and the walk test far from the start.
