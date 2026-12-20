# Performance patch (2026-12-20)

Asked for by Kyle (2026-12-20): "lets work on performance patch".
Branch `claude/project-thread-6eqtyd`, from main at PR 315.

## What was measured

Kyle's four F10 reports from his long-played world (Ryzen 7 5800X3D, Radeon RX 5600 XT 6 GB, 2560 x 1440, High, 300 m view; made before PR 300):

- 22 to 32 FPS, 1% low 7 to 11 FPS.
- The graphics card is the limit: 25 to 31 ms of GPU time a frame, for 20 to 24 million triangles and 4,400 to 5,700 draw calls, with 6.8 to 7.3 GB of video memory in use on a 6 GB card.
- "animals" 3 to 4 ms a frame for 23 to 28 animals, and one frame of 0.18 to 0.24 s in each run.
- 43,000 nodes and 347,000 entities (a new world has about 8,000 and 63,000).

Counted here at the start point on High:

- Tall grass: 4,992 clumps within 46 m, 1,780 to 5,092 triangles each, 15.0 million in all.
- Trees and scatter in tiles: 6.4 million within 300 m; terrain 2.4 million.
- An animal's step: 30 to 150 us, about 2 ms a frame for 35 animals on the 4-core test machine.

## What changed

- **Tall grass has detail levels.** The full clump within about 12 m, a copy with cubes twice the size to about 24 m, and four times beyond, handed over clump by clump through the shared dither.
  The grass goes from 15.0 to 4.4 million triangles; a whole frame in the four preview views from 12.0 to 13.5 million to 8.8 to 10.3 million.
  Before and after: `docs/previews/grass/detail_levels_before_after.jpg` and `_2.jpg`.
  Drawing a column also sets each MultiMesh's buffer whole instead of one clump at a time.
- **Wild animals more than 40 m from every player step ten times a second**, banking their time like far kept animals, so none is lost.

How each works is in `docs/design/tall-grass.md` and `docs/design/husbandry.md`.
No save change.

## Tested

- New smoke checks: each clump has lighter copies standing where the full one does; the levels hand over across the same distances; a column never misses a level its clumps need and hides the rest; a column's distances include height; a far wild animal banks its time, loses none and walks as far as a near one.
- Full smoke test (4 shards) and boot test.
- Rendered with the software renderer at 1280 x 720 from a meadow, before and after, same spot and views.
- Not measured: frame rate on a real graphics card. Kyle's next F10 run on this branch against one on main gives that.

## Left (question 1122)

- The built trees (pine, spruce, elm, yew) have no lighter far version: 6.4 million triangles within 300 m.
- Logs, stumps, fires and traps get a node each across the whole explored map.
- The 0.2 s animal frame in Kyle's reports was not reproduced here.
- An autosave still holds one frame about 0.2 s.
