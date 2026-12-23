# Low-sun shadows and snow, measured on one game copy (2026-12-23)

Block chose on a card (question 3322) that a separate thread measures the low sun's shadow casters and a clean snow run on one game copy before any change to the look.
Thread "Measure low-sun shadow and snow cost"; branch `claude/project-thread-jyuyg5`.
Nothing here changes how the game looks or plays.

## What was measured

- **Block's PC (RTX 4070, High, 2548 x 1067, one game copy):** a new scripted bench, `tools/bench/sun_bench.gd`, run through Remote Control with no keys pressed.
  It starts a world from the test seed that is never saved, holds the game clock, and turns the camera a full circle for each row as F10's sweep does, at the spawn (48 trees within 48 m) and in the thickest forest within 256 m (112 trees within 48 m).
  The report is `docs/benchmarks/block/sun_bench_2026-12-23T13-20-11.txt`.
- **Lavapipe in the cloud (High):** the shadow pass's triangles split by what casts them, by turning off one group's shadows at a time, at a sun of 47°, 20°, 10°, 6°, 3° and 1.5°.
  Lavapipe's times are noise at this size; its triangle and draw counts are exact.
- **Block's sunset run** (F10 on `main` 4a48370, before pull request 570, a co-op host in a storm, 01:28 his time on 2026-12-23) was read on his PC: 15.51 M shadow triangles and 8.33 ms of the card's time a frame, with the light at -1.1° to -2.8°.

## What the numbers show

- **The sun's height barely matters now.**
  On the 4070, in the forest, the shadow pass drew 8.05 M triangles at noon, 8.29 M at 20°, 8.18 M at 10°; at 4° it draws 4.62 M, because below 5° the light casts its shadows in one split (question 3310, pull request 570).
  The same 4° sun with two splits, as before that change, drew 8.11 M and took 6.74 ms of the card's time a frame against 5.00 ms with one split.
  At the spawn it is 2.2 to 2.5 M at every height and 1.8 M at 4°.
- **Block's 15.5 M was the place and two splits, not the sun.**
  His sunset run was in thicker forest than the spawn, with two splits at a grazing light: the sun at -1.1° handing the shadows to a rising moon.
  The bench never went over 8.3 M at the same settings, and the light below 5° now gets one split.
- **What shadows cost on this card:** about 1.3 ms a frame at the spawn (4.94 ms with shadows, 3.62 ms without) and 2.4 ms in the forest (6.52 against 4.10 ms) at noon.
  Every row ran at 93 to 108 FPS while the card needed 4 to 7 ms a frame, so on this PC the frame rate is held by the processor, not by shadows.
- **Snow costs nothing on the graphics card.**
  One copy, the moon up, the forest: 6.44 ms snowing against 6.50 ms clear; noon snowing 6.43 ms against 6.52 ms clear; the spawn the same within 0.1 ms.
  The 15.35 ms snowy night of 2026-12-23 was the second game copy sharing the card, as the earlier thread found (`docs/report/2026-12-23-snow-low-sun-gpu.md`).
- **The sunset run's 7.6 FPS 1% low was the processor:** single frames of 139 to 273 ms in "weather, snow and ice", the storm's lightning reading far land, fixed in pull request 572 (`docs/report/2026-12-23-spike-pass.md`).
  The bench's one low 1% (24.9 FPS, the spawn's first night row) is the clock being moved nine hours at once, not the night.

## What casts the shadows (lavapipe, the forest, High)

| Casters | noon, 2 splits | 6°, 2 splits | 3°, 1 split |
|---|---|---|---|
| The whole shadow pass (one view) | 7.83 M | 6.24 M | 3.91 M |
| Close-up pack trees (within 31 m, one MultiMesh per model) | 6.29 M | 4.61 M | 2.84 M |
| Close-up plants, stones and sticks (art-pack and voxel models near the camera) | 0.87 M | 0.82 M | 0.46 M |
| Built trees near the camera | 0.38 M | 0.38 M | 0.19 M |
| Every chunk past 64 m | 0.08 M | 0.23 M | 0.18 M |

- The close-up pack trees are 65 to 80 % of the shadow pass in the forest.
  Their models are heavy: a silver birch 66,000 to 113,000 triangles, a pedunculate oak 93,000 to 170,000.
- Each model is one MultiMesh holding every tree of that model within 31 m, and the renderer can only cull a MultiMesh whole.
  So each split of the shadow map draws all of them, and so does the camera, trees behind it too.
- Far land adds little: every chunk past 64 m together is under 0.25 M triangles, so a shorter shadow reach for land would save almost nothing (the F10 row "shadow distance 60 m" agrees).
- Some small things are heavier than they look: a chert or flint stone on the ground is about 9,500 triangles, a hazel coppice 14,000, a nettle 7,500.

## Cheap fixes that keep the look, ranked

1. **One MeshInstance3D per close-up pack tree instead of one MultiMesh per model** (question 3500; Block chose it with fix 2, built in this pull request, see "Built" below).
   The renderer still draws trees with the same mesh as one instanced draw, but it can cull each tree on its own, from each shadow split and from the camera.
   Tried on lavapipe in the forest, averaged over four directions: shadow pass 7.44 to 5.08 M triangles at noon (-32 %), 7.39 to 5.70 M at 10° (-23 %), 4.17 to 3.52 M at 3° (-16 %); the camera's 5.78 to 4.54 M (-21 %); draw calls the same or slightly fewer.
   The meshes, places and per-tree trunk step are the same, so the picture is the same; a build would check that pixel by pixel.
   About 35 trees are in reach in thick forest, so the extra nodes are few.
2. **The same for close-up plants, stones and sticks**, worth less (under 0.9 M triangles in the forest).
3. **Fewer triangles in the voxel stone and plant models where faces of the same colour lie flat side by side** (question 3501).
   A chert stone at about 9,500 triangles is near half an oak's trunk step; merging flat faces of one colour draws the same picture with fewer triangles.
   This needs a look at how `VoxelItems` builds its meshes first.

Not worth doing for cost: a shorter shadow distance for land (under 0.25 M triangles past 64 m), anything for snow, and more for the low sun (one split already halves it).
A lighter shadow-only tree model would cut most, but its shadows would differ a little, so it is a change to the look and is not proposed here.

## Built: close-up models culled one by one (question 3500)

Block chose (a), trees and small things.
`ModelNodes` draws what `EntityViews`' near models show: a pack tree is one MeshInstance3D each, sharing its model's mesh and trunk step, and a plant or ground item stays in a MultiMesh, which carries each one's fade band, but one per 16 m square instead of one per model.
The model's own MultiMesh keeps the mesh and settings and draws nothing.
One node per plant would need the fade band moved from the MultiMesh's custom data into an instance uniform in three shaders shared with held and placed things; the squares saved about as much on lavapipe (shadow pass 4.60 M against 4.55 M, camera 4.34 M against 4.31 M) for 23 more draws a pass.

Lavapipe, the forest at noon, averaged over four directions (shadow pass, camera):

| | Shadow triangles | Shadow draws | Camera triangles | Camera draws |
|---|---|---|---|---|
| One MultiMesh per model (main) | 7.44 M | 367 | 5.78 M | 733 |
| A node per tree | 5.08 M | 360 | 4.54 M | 711 |
| ... and plants and items per 16 m square (built) | 4.60 M | 383 | 4.34 M | 734 |

The picture is the same: a field of birch, oak and the other trees, plants and ground items drawn by `EntityViews` with sun shadows, shot from four camera spots at a fixed frame rate on lavapipe (Forward+), was pixel for pixel the same on `main` and on this branch (0 of 384,000 pixels differing in each).

Checks: `smoke_tree_pack` (a close-up pack tree is its own node with the model's mesh and trunk step, the model's MultiMesh empty, the nodes follow the Shadows option and go when the camera is far; plants and items in a MultiMesh per 16 m square, reused and dropped when empty) and `smoke_plant_fade` (counts what is drawn through `ModelNodes`).

## The bench

`godot --path . -s res://tools/bench/sun_bench.gd [-- --preset=N --sweep=S --spots=spawn,forest]`, with a window on a real graphics card and no other copy of the game open.
It writes `user://sun_bench_<date>.txt` beside F10's reports and takes about 6 to 10 minutes.
Kyle's RX 5600 XT, the Optimum tier's measure, can run the same rows to compare.
