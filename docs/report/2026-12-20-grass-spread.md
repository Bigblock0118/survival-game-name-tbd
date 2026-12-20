# Tall grass spread over its block, varied heights (2026-12-20)

Asked for by Block (2026-12-20): "Tall grass needs to spread more across a block not be so tightly grouped, heights and density should vary to avoid looking copy and pasted".
Branch `claude/project-thread-vdv4n4`.
Previews: `docs/previews/grass/spread_before_after.jpg`, and `grass-spread/` in the project files (v1 the first draft, v2 with the drift, with the shot script `_shot_grass.gd`).

## What the player sees

- Each block of tall grass grows 3 to 5 smaller tufts unevenly over the block instead of one narrow tuft in its middle.
- Clumps are drawn off their block's middle, bunched into loose groups with gaps between, so a meadow no longer reads as rows on a grid (Block's second look: "the placement is too uniform"); they never lean into a wall or out over a drop.
- Stands differ in height: taller and shorter patches a few metres across, each stand its own height within them, and each tuft in a stand its own.
- Stands face every way, are a little wider one way than the other, and lean a little.
- The clump shapes (meadow, fine, tussock, turf) and the seed heads still grow mostly in their own patches, but mix block by block, so a patch is not one shape copied.

## How it works

- `GrassClumps.spread` (new helper, `scripts/world/grass_clumps.gd`) rebuilds a clump shape's voxel cells as tufts: split by direction from the middle, drawn in, turned by quarter turns, stretched or shrunk upward row by row (no gaps), and moved out, then pulled back in until all of it lies within `within_m` of the middle.
  Settings: `clump_spread` in `data/plants.json` tall_grass.
- `TallGrassView.clump_cells` gives the spread cells; the full clump (`voxel_mesh`) and its lighter far copies (`voxel_mesh_coarse`) are both built from them, so the detail levels still stand where the full clump does.
- `TallGrass.drift_at` gives each stand's offset (toward a point in its 3 m square, plus a nudge, at most `drift_m`); `TallGrassView._placed` drops it toward a side that isn't open ground (`open_beside`, which reads only loaded columns).
- `TallGrass.height_at` gives each stand's height share (`height_patch_m`, `height_swing`, `height_jitter`); `TallGrassView._stand_instance` turns each stand any way, stretches it (`stretch`) and leans it (`lean`) by its look hash.
- `TallGrass.model_at` and `seeds_at` mix block by block with their own hashes (`model_mix`, `seeding_mix`).
- Every clump is still full-size (`fill_at` unchanged), but no longer centred: question 1193 asks Kyle, since question 461 was his choice.

## Cost

- The same number of clumps, MultiMeshes and draw calls as before.
- Triangles per clump fall by about a fifth (drawing the tufts in merges some cells): meadow 3,556 to 2,732, fine 4,420 to 3,384, tussock and turf 1,780 to 1,512, seeded 5,092 to 3,824; the lighter copies fall too.
- The drift costs a few block reads per stand when a column is scanned (within `SCAN_BUDGET_US`), nothing per frame.
- The spread is worked out once when the meshes are built, from about 2,000 cells.

## Tests

- `tests/smoke_grass_spread.gd` (new step `smoke_grass_spread`): each clump has at least 3 tufts with a wider base, stays within `within_m`, draws no more triangles than its source; heights range widely and neighbours differ; shapes and seed heads mix between neighbours; 300 drawn stands face many headings, most lean, and every one stays inside its block; drift stays within `drift_m`, moves most stands, and is dropped toward a wall.
- The existing grass checks (`smoke_grass_scatter`, `smoke_plant_fade`, `smoke_ground_items`, the clump shape checks in `smoke_test.gd`) pass unchanged.

## Left open

- Questions 1190 (tufts and spacing), 1191 (height range), 1192 (how much shapes and seed heads mix), 1193 (clumps off centre, for Kyle).
- Not measured on a real graphics card; the triangle count only falls.
