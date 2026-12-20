# Tall grass drawn twice as far (2026-12-20)

Asked for by Block (2026-12-20, after the scattered tufts): "Can we render distant grass more without hurting fps".
Branch `claude/project-thread-i4ufcs`, on top of the scattered tufts (`2026-12-20-grass-tufts.md`).

## What changed

- Grass reaches 92 m from the player where it reached 46 m (`TallGrassView.DRAW_M`), and fades in over the last 16 m.
- Past 30 to 34 m a stand is one distant tuft: three square blades, 24 triangles, sized and coloured as the stand (`make_distant_mesh`, `shape_tints`, `LOD_DISTANT_M`).
- The distant tufts of four chunk columns share one MultiMesh, a 32 m tile (`DISTANT_TILE`, `_flush_tiles`).
- Only columns within 40 m have their tufts laid out and their own nodes; further columns are scanned for their stands alone, by row (`TallGrass.row_stands`, `VoxelWorld.surface_row`).
- The view's frame step finds the columns to draw only when the player has moved 1 m, sets the levels shown only when the camera has moved 0.5 m, and looks at columns for changes a few a frame in turn.
- The reach follows the view distance option (`reach_for`), and a far column whose ground isn't made yet waits instead of making it on the main thread.
- Nothing about the grass's rules changed: which blocks carry a stand, yields, regrowth, pulling and cutting are as before.

## Cost, measured

Six spots of the test world (seed 20261215), every grass node in range counted, headless.

| | reach | draw calls | triangles drawn |
| --- | --- | --- | --- |
| Whole clumps (main before the tufts) | 46 m | 1,654 | 8.29 M |
| Scattered tufts | 46 m | 1,401 | 6.93 M |
| Scattered tufts with distant tufts | 92 m | 1,341 | 7.50 M |

The view's own frame step on the main thread, on the 4-core cloud machine:

| | standing | walking 5 m/s, mean | worst step |
| --- | --- | --- | --- |
| Scattered tufts, 46 m | 90 µs | 587 µs | 4.9 ms |
| With distant tufts, 92 m | 26 µs | 601 µs | 4.1 ms |

Finding all the grass around a new spot takes about 1.0 s spread over about 300 frames (0.5 s for 46 m before), nearest columns first.

Not measured: the frame rate on a real graphics card.
The cloud machine has none, so the F10 benchmark on Block's PC, before and after, is the real test.

## Checks

- New `tests/smoke_grass_far.gd` (step `smoke_grass_far`): the reach rules, the distant mesh, the row scan against the block-by-block rules (3,570 stands, half blocks, a roofed stand), a column drawn far, near and far again beside a neighbour in its tile, a stand pulled far off, and the view run standing and walking 40 m.
- `tests/smoke_plant_fade.gd` updated for the new reach and the distant level (its three checks that named the 46 m reach and three levels).

## Open

- Question 1274: how far grass should reach, and whether it should be a Graphics option.
- Question 1275: where a stand becomes one distant tuft (30 to 34 m built).
- Question 1193 still needs Kyle (tufts off the block's middle).

## Previews

`docs/previews/grass/far_*_before_after.jpg`: the same cameras before (46 m) and after (92 m).
