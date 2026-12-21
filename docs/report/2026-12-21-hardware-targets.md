# Hardware targets check (2026-12-21)

Block set Vintage Story's three published hardware tiers as the game's targets (`docs/roadmap/hardware-targets.md`).
This is how far `main` (`a939800`) is from each, measured in a cloud container: a 4-core 2.1 GHz Xeon with no graphics card.
No game code changed; the choices are questions 1610 to 1617 (and 1629, a preset below Low, from the voxel speed research).

## How it was measured

- **Script time per frame:** the lag probe tools (`/mnt/project-files/tools/lag-probe/`, `walk_probe.gd` on an instrumented copy), headless: boot, stand 10 s, walk 60 s at 5 m/s, stand 20 s.
  Run on Low and Medium with all 4 threads, and on Low with the game held to 2 threads (`taskset` to two cores, `WorkerThreads` and Godot's worker pool set to 2).
- **Memory:** the game's resident memory, sampled every 3 s during those runs.
- **Draws and triangles by part:** `dc_probe.gd` on lavapipe (Vulkan in software), one view after 60 s of loading, at Low and High; hiding each group of nodes in turn.
  Counts are exact; times on lavapipe are not.
- **Old graphics cards:** the game started with `--rendering-method gl_compatibility` on Mesa's software OpenGL, the renderer Godot falls back to on a card without Vulkan, Direct3D 12 or Metal 3.

## Results

Script time, headless (no drawing), average ms a frame:

| Run | Standing | Walking (p95) | Standing 20 s after the walk |
|---|---|---|---|
| Low, 4 threads | 19.5 | 24.8 (39.0) | 28.2 |
| Low, 2 threads | 15.4 | 19.5 (40.2) | 30.2 |
| Medium, 4 threads | 16.1 | 22.1 (39.9) | 29.8 |

- The preset changes the script time very little: Low only lowers what the graphics card does.
- `EntityViews._process` is the largest part: about 5.5 to 6.3 ms a frame while walking and about 13 ms a frame (with `_rebuild_near_trees` 4.3 ms of it) for the 20 s after stopping, in every run (question 1614).
- No frame went over 100 ms in any run.
- Loading a new game took 43 to 51 s headless, from an SSD.

Memory: 2.4 to 2.5 GB resident after loading and the walk, in all three runs; video memory at Low was 0.7 to 0.8 GB on the software renderers.

Draws and triangles in one view (lavapipe, Forward+):

| Part | Low draws | Low triangles | High draws | High triangles |
|---|---|---|---|---|
| Whole view | 569 | 1,840,000 | 1,840 | 4,230,000 |
| Art-pack tree and plant models | 54 | 837,000 | 95 | 2,272,000 |
| Tall grass | 19 | 747,000 | not split | not split |
| Built trees near the player | 8 | 164,000 | about 0 | 469,000 |
| Animals (59) | 309 | 11,000 | 527 | 11,000 |
| Ground (chunk meshes) | 86 | 55,000 | 586 | 495,000 |
| Tile batches | 22 | 20,000 | 147 | 91,000 |
| Fallen logs | 70 | 5,000 | 340 | 19,000 |

- High's numbers include the sun's shadow pass (turning shadows off took away 694 draws and 2 million triangles); Low has no shadows.
- At Low, tall grass and tree models are 85% of the triangles, and animals are over half the draws.

Old graphics cards (Compatibility renderer, software OpenGL):

- The game boots and draws; the only warning is that rain splashes use particle sub-emitters, which this renderer lacks.
- The picture is lighter than Forward+ (seen before, in the tall grass tone work), and ambient occlusion is not available.
- At the same spot it made 457 draws and 1.47 million triangles, against 137 draws and 0.89 million in Forward+ on lavapipe.

## What this says about each tier

- **Minimum (25 FPS on Low):** the scripts alone take 15 to 30 ms a frame here, and a 2nd generation i3 is roughly as fast per thread, which leaves only 10 to 25 ms of the 40 ms frame for drawing.
  An HD 620 draws far fewer triangles than the 1.84 million in Low's view; tall grass and tree models are where Low can shed most.
  A GT 440 can only run the Compatibility renderer, which nobody has played.
  Memory fits 8 GB for a session near home, but grows with travel and is never freed.
- **Recommended (30 FPS on Medium):** the processor side looks met (a 4-core Ryzen is faster than this machine); the graphics side needs Block's GTX 1050 laptop on Medium.
- **Optimum (60 FPS on High):** needs Kyle's RX 5600 XT run on High after the draw call pass (PR 371); his earlier High runs were limited by the graphics card at 25 to 31 ms a frame.

## Not measured here

Real frame rates on any graphics card: the container has none.
The F10 benchmark on Block's machines and Kyle's PC is the only way (the list is in the roadmap file).
