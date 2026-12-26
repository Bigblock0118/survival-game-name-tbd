# 2026-12-26: the tree stutter on the hour

Block's F10 run on test build f14f8b73 (i7-12700F, RTX 4070, 2026-12-25 18:47) had its five slowest frames, 35 to 47 ms, in "trees and things (EntityViews)", 18 to 29 ms each on frames 392 to 398 and again on frame 1121.
His second run 19 minutes later peaked at 0.8 ms there.

## Cause

The first run's sweep went from 08:57 to 09:07 game time, so it crossed 09:00 about six seconds in, near frame 400; the second ran from 12:06 to 12:16 and crossed no hour.
Every game hour `EntityViews` marks every built tile to be drawn again, so plants move through their growth stages.
Each tile within reach of the near models (about 67 m) also set `_models_dirty` when it was rebuilt, so for each of the first several frames, while the nearest tiles were drawn, every model near the camera was found and placed again (`_rebuild_models` and `_rebuild_near_trees`), about 10 ms a frame on top of the tile's own build.
A probe on main here (High, 107 tiles built) turned the hour and timed `EntityViews._process`: 15 to 23 ms on each of the first 8 frames, then 4 to 9 ms for about 90 more frames while the rest of the tiles came in.
The tide's redraw of seaweed tiles took the same path.
Frame 1121 (about 09:05) is probably one near tile drawn again for a changed tree or plant, which still finds the near models again, as it must; not confirmed.

The first run was also slower overall (67 against 106 FPS average): its single-thread meshing took 3.86 ms a chunk against 2.89, and a single-chunk remesh 10.8 ms against 7.9, on the same build and the same chunks, so the processor itself ran about a third slower then (another program busy, or the game held on the slower cores).
It also had more land in memory (18 regions against 14, 144,000 entities against 119,000).
That explains the lower average, not a part jumping from under 1 ms to 29 ms.

## Change

Tiles marked only for the hour or the tide go in `_restyle_tiles`: the hour asks for the near models once, and such a tile doesn't ask again when it is built.
A change to anything in a tile (`_index`, `_unindex`, a far region let go) takes it out, so a tile whose things changed still finds the near models again.
With the probe again: one frame of about 17 to 21 ms on the hour itself (the one model search and the first tile), then 4 to 11 ms frames while the tiles are drawn, as before.

## Still open

Each tile is still drawn again every hour, about 3 ms a tile here, and at least one a frame however long it takes, so the hour costs a few milliseconds a frame for about a second and a half.
Drawing again only the tiles whose plants changed stage would remove that; not done here.

## Tests

`tests/smoke_hour_redraw.gd` (found step): after the hour every tile left to draw is marked for the hour only and the near models were found once; drawing them doesn't ask again; a change to a thing in a marked tile still does.
`--only=smoke_hour_redraw,smoke_streaming,smoke_low_trims,smoke_draw_calls`: 95 passed, 0 failed.
