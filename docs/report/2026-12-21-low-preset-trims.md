# The Low preset trims (2026-12-21)

Block answered questions 1611 to 1614 and 903 on cards (2026-12-21); this branch (`claude/project-thread-ll9tns`) builds them.
They come from the hardware targets check (`docs/report/2026-12-21-hardware-targets.md`), which looked at what the Minimum tier's Low preset still draws.

## What was built

- **Question 1611, grass on Low:** Low draws tall grass to 24 m, and the Grass distance option has an Off step (Off, 24, 46, 70, 92 m).
  The tufts thin out over a shorter band on a short reach (`TallGrassView.fade_band`), so the grass near the player is not thinned from 8 m out.
- **Question 1612, trees on Low:** a new Graphics option, Tree detail distance (30, 45, 60 m), is where built trees (pine, spruce, elm, yew) hand over from their parts to their baked far view.
  Low uses 30 m, Medium and High 60 m as before (`EntityViews.set_tree_distance`).
  Pack trees (birch, oak) already hand over at 25 m and plant models at 40 m, so those stay as they are, as Block chose.
- **Question 1613, animals past 30 m:** drawn as one joined mesh on every preset (`AnimalFar`, `surface_baked.gdshader`).
  The mesh is built once per species and age and shared; the parts come back inside 27 m, so one on the edge doesn't flicker.
- **Question 1614, `EntityViews` standing still:** found and fixed (below).
- **Question 903, frame target:** a Graphics option, Frame target for loading (30, 45, 60, 90, 120, 144 fps; 60 unless changed), the frame rate the shared background budget fills up to when no frame limit is set.

## Numbers

Measured in the cloud container (4 cores, no graphics card); frame times are for comparing builds, not a gaming PC.

**Draws and triangles at Low** (lavapipe, Forward+, one view after 70 s of loading, four directions from the same spot; `main` `77c23c2` against this branch):

| View | Draws before | Draws after | Triangles before | Triangles after | Animal draws before | after |
|---|---|---|---|---|---|---|
| 1 | 634 | 444 | 1,934,625 | 1,837,045 | 351 | 160 |
| 2 | 328 | 289 | 1,772,593 | 1,687,745 | 95 | 55 |
| 3 | 267 | 266 | 1,576,176 | 1,518,474 | 37 | 31 |
| 4 | 325 | 325 | 2,275,495 | 2,191,967 | 42 | 42 |

- The animals' share fell by about half where many are far away (view 1: 351 to 160 draws).
  Where the animals are all within 30 m (view 4) nothing changes, as it should.
- Triangles fell by 4 to 5%, from the 30 m tree hand-over.
- **The grass did not lose the three quarters the question estimated.**
  In these views the grass made 840,000 to 1,060,000 triangles with the reach at 46 m and the same with it at 24 m: past about 13 m a tuft is already drawn from a lighter copy, and past 34 m a whole stand is one 24-triangle tuft, so the far grass was cheap and the cost is the grass within 24 m.
  Its draws did fall (27 to 17 in view 1).
  So Low's 24 m saves draws and the memory of far columns, not triangles; cutting the triangles needs the detail levels to hand over nearer (question 1711).

**Picture check of the joined animals** (lavapipe, eight species 35 m away, parts against joined): 374 of 384,000 pixels differ; the differences are the idle head, ear and tail movement of the parts version (the joined mesh is the rest pose), and the fur texture matches.

**`EntityViews` standing still after a long walk** (the lag probe, Low, 60 s walk at 5 m/s, then 20 s standing):

| | Before | After |
|---|---|---|
| `EntityViews` per frame, 20 s after stopping | 9.9 ms (14.6 ms worst) | 0.4 ms |
| whole frame, average | 22.5 to 25.2 ms | 9.4 ms |

## Question 1614: what it was

`_rebuild_near_trees` builds the shapes of built trees up to 40 m past the hand-over ahead of the camera, a budget a frame (3 ms), and when the list was longer than a frame's budget it set the models dirty.
Setting them dirty made the next frame find every plant, item and tree model around the camera again (6 ms) and every tree again (2 ms), only to build a few more trees.
With a few thousand trees ahead that went on every frame for as long as it took, which was the 13 ms measured 20 s after the walk.
It is now a list of tree ids (`_warm_left`) that `_step_warm_trees` works through a budget a frame, without finding anything again.
Nothing is built that wasn't before; the same trees are built in the same order.

Also seen, not changed: in the walk phase, three frames of about 90 ms each in `EntityViews._process_step` (a model batch built in one frame) and three of about 90 ms in region building, the same on `main`.

## Checks

`tests/smoke_low_trims.gd` (new): the Tree detail distance option and Low's 30 m, the far view fading in over the same span as the parts fade out, a pine 45 m away drawn from parts at 60 m and not at 30 m; the joined mesh of six species keeps every triangle and is as big as its parts, shares one mesh per species and age, swaps in at 30 m and back at 27 m, and never with no camera; the frame target option and a frame limit winning over it; trees ahead built over several frames without asking for the models again.
`tests/smoke_grass_distance.gd`: the Off and 24 m steps, Low's 24 m, the narrower fade band, columns let go at 24 m and none kept when Off.
Changed on purpose: `smoke_grass_distance` expected Low at 46 m and an option of 46, 70, 92; it expects 24 and Off, 24, 46, 70, 92 now.

## Left for Block

- Question 1711 (grass detail on Low) and the others in `docs/questions/q1710-low-preset-trims.md`.
- Real frame rates on the K10 (Minimum tier stand-in) and VivoBook (Recommended) with this build: the cloud machine can't say whether Low reaches 25 FPS on an HD 620.
