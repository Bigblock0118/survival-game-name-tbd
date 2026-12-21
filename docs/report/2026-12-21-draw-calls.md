# Draw call pass (2026-12-21)

From Block's F10 report of 2026-12-21 08:16 (High, RTX 4070, i7-12700F, 2548 x 1067, no debugger), passed on by the coordinator with Block's yes to a lag thread.
Branch `claude/project-thread-wa87b7`, pull request 371.

## What the report said

28 FPS: 19.2 ms of the 35.5 ms frame was the engine's draw step, but only 5 ms of it the renderer's own measured time, and the graphics card took 5.5 ms.
The step followed view distance (96 m: 8.2 ms) and not triangles (PR 357 had halved them with no change in frame rate).
In Godot 4.8 the renderer replays every draw into the graphics card's command list when the frame ends (`RenderingDevice._end_frame`, `draw_graph.end`), outside the time it measures, so that part grows with the number of draws.

## What makes the draws

A census on lavapipe at High (one view, each group of nodes hidden in turn, `RENDER_TOTAL_DRAW_CALLS_IN_FRAME`; probes in `/mnt/project-files/tools/lag-probe/`):

- 3,981 draws in all.
- Animals 1,975: 58 animals, every box part with its own mesh, so none could be drawn together.
- The ground's chunks about 850.
- `EntityViews`' tile MultiMeshes 547: about 1,400 of them over the view, the far views averaging four trees each.
- Fallen logs about 300 (2,900 loaded, a cylinder, split lines and limbs each).
- Art-pack models near the camera about 120.

## What changed

- Animal parts share one mesh per size (`AnimalModels._box`, `_sphere`), so the renderer draws the same part of every animal of a species as one instanced draw.
- `TileBatches` draws `EntityViews`' tiles a block of 4 x 4 tiles at a time: one MultiMesh per part and block instead of per part and tile, each tile's part still cut off at its own distance from the camera as the engine did.
- Tiles marked while out of range wait apart and are looked at when the player has moved 4 m, instead of being looped and sorted every frame (about 850 of them in the census).

The same view after: 2,141 draws (animals 526, tiles 133); `EntityViews` holds about 240 MultiMeshes instead of 1,400.

## Same picture

EntityViews alone with about 5,000 trees, plants and ground items, shot at a fixed frame rate with Forward+ on lavapipe from 8 camera spots (in the forest and from 30 m up looking out to the view's edge, two of them 1.1 m apart to cross tiles' cut-off distances): 0 pixels differ from main.

## Tests

New smoke step `smoke_draw_calls`; `smoke_tree_pack` and `smoke_plant_fade` read tile parts through `EntityViews.tile_parts` and `part_material`.

## Left

- Block's F10 run on this branch, to compare with the 08:16 report.
- The ground's chunks (question 1550) and the fallen logs (question 1551), if the draw step is still well above the renderer's own time.
