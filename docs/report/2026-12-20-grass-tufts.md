# Tall grass drawn as scattered tufts (2026-12-20)

Asked for by Block (2026-12-20): "Tall grass needs to spread more across a block not be so tightly grouped, heights and density should vary to avoid looking copy and pasted"; then "the placement is too uniform it looks too unnatural, with the next preview try to keep it's effects on graphics minimal"; then "We need some more sparse areas, as well as another transition from one block to the next".
Branch `claude/project-thread-i4ufcs`.
It replaces the earlier attempt on `claude/project-thread-vdv4n4` (pull request 327, not merged).

## Cause

A stand was one voxel clump in the middle of its block.
However the clump was shaped or shifted, a meadow read as one plant per square: a grid.
Grass also stopped at full height: a block either carried a whole clump or nothing, so there was no thin grass between thick grass and bare ground.

## What changed

- `GrassTufts` (new, `scripts/world/grass_tufts.gd`) cuts each voxel clump into 2 or 3 tufts and sets out the spots tufts stand on: a 13 m tile of 3 spots a block that wraps, each spot put where it is furthest from its neighbours, across block edges too.
- `TallGrassView` draws a stand as 1 to 3 tufts on those spots, each turned any way, with its own height, width and lean.
  A tuft's foot stays on its own block; its blades may lean over the next block where that is open ground, and keep back from a wall.
- `TallGrass.thick_at` says how full a stand is drawn: one short, narrow tuft where few blocks carry a stand, three tall ones where most do, and thin inside sparse stretches about 12 m across over about 30% of the land, eased in over a few blocks.
  `TallGrass.height_at` swings heights in patches 9 m wide.
- Settings are `tufts`, each model's `tufts` and `seeded_tufts` in `data/plants.json`.
- Only the drawing changed.
  Which blocks carry a stand (about 70%, Kyle, question 460), what a pull gives, regrowth, pressing flat under dropped items and clearing under plants all work as before.

## Cost

Measured headless at six spots of the test world (seed 20261215), everything within the grass's 46 m, each tuft counted at the detail level its distance gives it.

| | Whole clumps (main) | Tufts |
|---|---|---|
| Stands | 34,888 | 34,886 |
| Draw calls | 1,654 | 1,401 |
| Triangles drawn | 8.29 million | 6.93 million |
| Triangles sent to the card | 37.69 million | 31.74 million |

Lower at every one of the six spots.
Three things pay for the extra tufts: tussock and short turf are one clump at two heights and now share one MultiMesh; the furthest detail level draws only a stand's first two tufts; and a thin stand is one small tuft where it was a whole clump.
Finding a chunk column's stands takes about a quarter longer (it lays out every tuft), still spread over frames by the 3 ms budget; a redraw is cheaper than before, since it rewrites only the stands that changed.
Not measured on a real graphics card: the cloud machines have none.

## Tests

`tests/smoke_grass_tufts.gd` (30 checks): the cut (no part left hanging, feet on the middle), the scatter (inside the block, off its middle, never crowding across an edge), tuft counts, sparse stretches and gradual steps, and a real piece of meadow as the view lays it out (1 to 3 tufts a stand, feet on their own block, thin grass shorter, the far level's subset, no more triangles than the whole clumps, keeping back from a wall, a pulled stand growing back).
The checks of grass pressed flat (`smoke_ground_items.gd`) and of the stand left out under a plant (`smoke_plant_room.gd`) read the view through `stand_height` and `stands_drawn` now, since a stand is no longer one instance.
Smoke test 4,970 passed, 0 failed over the 4 shards; boot test passes.

## Previews

`docs/previews/grass/tufts_top_before_after.jpg`, `tufts_eye_before_after.jpg`, `tufts_close_before_after.jpg`.

## Open

Questions 1270 to 1273 (`docs/questions/q1270-grass-tufts.md`): what "another transition" meant, how much land is sparse, how full thick grass is, whether thin grass gives less.
Question 1193 needs Kyle: the tufts stand off the block's middle, which changes how question 461's centred clumps look.
