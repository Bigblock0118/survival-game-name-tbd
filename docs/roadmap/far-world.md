# A world that feels endless

Asked for by Block, 2026-12-26: "8km is way to small i thought we set biom changes, southern, northern etc to start at 10k? it should take hours to run and feel infinite".
Before this the map opened about 8 km each way from the start and the climate changed over about 5 km each way (Block, questions 160 and 164, 2026-12-17).
Block answered question 91000 on a card the same day: no edge, the start's climate for 10 km each way, then the change over the next 10 km (`docs/questions/q91000-far-world.md`).
Block then asked for a plan before any change ("we need a plan before we make changes", 2026-12-26): nothing below is built further, and nothing merges, until he agrees it.
Block's direction on size (2026-12-26): "500km seems like a better minimum world border ideally larger", and of a floating origin, "moving origin is bad for co-op and would make servers pointless".
So the border is at least 500 km each way (decided by Block); how it is reached is question 91001, open.

## Why the map stopped at 8 km, and why 500 km needs more than a floating origin

- Godot's official 4.8 builds keep positions in single precision; its documentation calls that fine on foot only within about 8192 by 8192 m round the origin, and past that close-up things visibly shake.
- A floating origin (the drawn world kept centred on the camera) cures the shaking on screen, but the positions the game itself keeps are the same single-precision numbers.
  Godot's documentation gives their smallest step as 8 mm at 65 km (its "maximum recommended single-precision range for any 3D game"), 16 mm at 131 km, 31 mm from 262 km and 62 mm past 524 km.
  A walking step is about 7 cm a frame, so 500 km out players, animals and placed things would snap, on the host as on screens.
- So on the official build a floating origin reaches about 65 km, and a 500 km border needs one of two things: a double-precision build of the engine, or every position the game keeps stored another way (a region and an offset).

## The routes (question 91001, open, asked of Block on a card 2026-12-26)

1. **A double-precision build of Godot 4.8 (recommended, not decided).**
   The same 4.8 stable source, unmodified, compiled with `precision=double`: the editor for both developers' PCs and for CI, and the export templates.
   Positions stay exact far past 1,000 km, nothing is shifted, and the host, a dedicated server and every player keep one set of coordinates.
   It changes the "Godot 4.8 stable only" rule under "Leave alone" in `CLAUDE.md`, so it needs Block's or Kyle's approval, and Kyle has to install the new editor.
   Host and players must run the same kind of build, a plugin with native code must be compiled for double precision too, and Godot warns of a speed and memory cost, not yet measured for this game.
2. **The official build with a floating origin:** a border of about 65 km, which does not meet Block's 500 km.
3. **The official build with every position stored as a region and an offset:** any border, but a rewrite of every system that holds a position (883 lines in 181 files read an entity's or player's `pos` on main), every co-op message and the save.

## Plan, if the double-precision build is chosen (nothing built)

1. **Trial, with no change to the game:** compile the double-precision build in a scratch folder and run the game's tests on it, for build time, test results, speed and memory.
2. **Engine switch, one pull request, no gameplay change:** a workflow that compiles the editor and export templates from the official source and publishes them, CI moved onto them, the rule text here and in `CONVENTIONS.md`, a check at start that refuses a single-precision build (the `double` feature tag), and the build kind added to the co-op join check.
   Tested with the full smoke, boot and walk tests on the new build and F10 runs before and after on Block's and Kyle's PCs.
3. **Drawing far out:** graphics cards still work in single precision, so the shaders that paint by world position (ground textures and snow, water waves, grass sway, tree and plant colour seeds: 6 of 23) work from a nearby anchor, and batches and number buffers that hold world positions are anchored locally.
   Checked with pictures 500 km out with the game's own renderer and a look on Block's PC.
4. **The bigger map and the climate distances** (question 91000 answered; not started): `WorldGenerator.SPAN_REGIONS` and `latitude_deg`, rivers that keep above the map floor however far south they run, `GeneratedEntities`' packed chunk column (16 bits, good to 524 km) widened, and rules written in distances (such as the rare tin moors "within the 8 km", question 2506) read again (questions 91002 to 91004).
5. **Long trips:** memory and save size on a long scripted walk, co-op with players far apart, maps far out.

## The first pass on the draft (parked)

Branch `claude/project-thread-oz3lm8`, pull request 910, holds a first pass of a floating origin (`WorldOrigin`, about 60 converted lines in 21 files, 6 shaders, the step `smoke_world_origin`), written before Block asked for a plan; only its own smoke step has been run.
If the double-precision build is chosen it is taken out, since nothing then needs to shift; what it found about the six shaders carries over to step 3.
