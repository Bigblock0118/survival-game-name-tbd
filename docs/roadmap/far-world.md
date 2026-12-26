# A world that feels endless

Asked for by Block, 2026-12-26: "8km is way to small i thought we set biom changes, southern, northern etc to start at 10k? it should take hours to run and feel infinite".
Before this the map opened about 8 km each way from the start and the climate changed over about 5 km each way (Block, questions 160 and 164, 2026-12-17).
Block answered question 91000 on a card the same day: no edge, the start's climate for 10 km each way, then the change over the next 10 km (`docs/questions/q91000-far-world.md`).
Block then asked for a plan before any change ("we need a plan before we make changes", 2026-12-26): nothing below is built further, and nothing merges, until he agrees it.

## Why the map stopped at 8 km

- Godot's official 4.8 builds keep positions in single precision; its documentation calls that fine on foot only within about 8192 by 8192 m round the origin, and past that close-up things visibly shake.
- A double-precision engine build would need a custom build of the engine, which "Leave alone" rules out.
- So a bigger map keeps the drawn world centred on the camera instead: a floating origin.

## Plan

1. **Floating origin (a first pass on branch `claude/project-thread-oz3lm8`, pull request 910, parked; only its own smoke step has been run).**
   Every world node is a child of `main`, and the game has no Godot physics, so `main` itself is moved by minus the origin when the camera strays far enough from it, in whole region steps, with the height left alone.
   Game state, saves and every node's own position stay in world coordinates; only what is drawn moves.
   Code that reads a `global_position` as a place in the world adds the origin back, and shaders that read world positions add the `world_origin` shader global (whole numbers kept apart from the fraction, so block hashes and texture coordinates stay exact far out).
   Next step, once Block agrees the plan: the full smoke, boot and walk tests, a walk test started far out, pictures with the game's own renderer at 50 km, and a look on Block's PC.
2. **The bigger map and the climate distances** (question 91000 answered; not started): `WorldGenerator.SPAN_REGIONS` and `latitude_deg`, rivers that keep above the map floor however far south they run, and rules written in distances (such as the rare tin moors "within the 8 km", question 2506) read again.
3. **Long trips:** memory and save size on a walk of tens of kilometres, co-op with players far apart (each copy keeps its own origin), and the walk test far from the start.
