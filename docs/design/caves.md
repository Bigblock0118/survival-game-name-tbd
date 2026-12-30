# Caves, fissures and rock shelters (current design)

World generation phase 3 (asked for by Block, 2026-12-18; questions 660 to 667).
This is how the game works right now: an early draft that may change.
When a branch changes this system, it updates this file in the same pull request.

- `Caves` (`scripts/world/caves.gd`, static) lays out a region's caves once its column data exists (`WorldGenerator._columns_done`, main thread) from the seed and that data: karst systems, fissures and rock shelters, as passages (elliptic capsules: two end points, a half width and a half height; `Caves.STRIDE` floats each).
  Numbers in `data/caves.json` (validated by `GameData`).
- Karst systems (Block, question 660): each starts at a mouth on a limestone hillside (enough limestone under it, away from water) and winds uphill into the hill in 3 m steps, staying `roof_min` blocks under the ground and above the bottom of the limestone, with side passages and the odd chamber.
  Passages have flat floors and rough walls.
- Fissures follow each region's fault line (`Geology.fault_of`), open to the sky and a few blocks deep; rock shelters are short wide overhangs cut into steep hillsides.
- Sea caves (Kyle, question 4957; first draft on main (pull request 810)): `_sea_caves` cuts up to three a region level into the foot of a low sea cliff (`TidePools.cliff_h`) at high-water level, and `_sea_water` (after `_pools`, in `carve_end`) gives their floor sea water and a mouth cut down through the foot ledge the sea's water; carving keeps `water_clear_m` from water except on a sea cliff. Their water takes the tide: `docs/design/sea.md`.
- Cave camps (Kyle, 2026-12-23; `docs/design/cave-camps.md`): a region whose roll comes under `CaveCamps`' "shelter_chance" cuts its first rock shelter bigger for a camp, and `layout` lists it and the chambers far enough along a main passage in `rooms`, for `CaveCamps.place_region`.
  Both look for sandstone or granite first and otherwise form in any rock (Block, question 665).
- Carving: each chunk column's data gets its cave's open spans per block column (`VoxelWorld.columns[cc][6]`: column index to `[bottom, top]` pairs).
  Where a span reaches within `roof_min` of the ground, the column's height is lowered to the cave floor (bare rock): the mouth, read by `gen_height`, placement and everything else.
  Caves keep `margin` blocks from region edges, so a neighbouring region's early border columns are never carved and regions come out the same in any build order.
  Caves keep `water_clear_m` from water and never go under a river or pond (they are dry; question 666).
- Blocks: `Caves.cave_block` gives the cave's block at a point (air, a clay floor patch, or a formation), read by `WorldGenerator.fill_column` (worker threads) and `gen_block`.
  Stalagmites and stalactites are shapes (`stalagmite`, `stalactite` in `data/blocks.json`, texture `speleothem`) outside the identity palette, so the fill leaves their blocks open and `Caves.stamp` sets them after the fill as generator output (a changed chunk keeps its own blocks).
  A stalactite `hangs`: it is held up by the solid block above it (`Shapes.supported`).
  Taken down, a formation gives limestone rubble.
- Finds (question 663): `WorldGenerator._cave_finds` puts old bones, red ochre seams (`ochre_seam` plants; on rock, never on a clay patch) and chert stones on cave floors deep enough in, last in each column's entity list.
- Pools (question 666): `Caves._pools` (after carving) finds flat stretches of the lowest cave floor walled in by rock at their height on every side (`_rock_at`), at most `pools.max_cells` blocks, and fills `pools.chance` of them one block deep; they are kept per column as `col[7]` (block index -> pool top y), and `fill_column` and `gen_block` put generator water there (formations on a pool floor give way to water).
- Springs (question 666): `Caves._springs` (before the pools) lets `springs.chance` of the karst mouths (`layout` hands them back) out as a stream; `_spring_path` floods the ground heights from the mouth in order of height (the way a pool would fill and spill, first in first out within a height so flats are crossed straight) until it meets water, at most `springs.max_m` blocks out and `springs.max_visit` blocks looked at, inside the region's own columns.
  A region made in the background traces its springs a little each frame (`Caves.water_some`, one mouth after another, the search itself stopping and going on through `_spring_path_some`): one mouth whose water is out of reach looks at `springs.max_visit` blocks, 30 ms and more in one go (the stutter pass, 2026-12-19); the same streams come out.
  Water levels never rise downstream and stay at or under the banks; a stream that would cut more than `springs.max_cut` blocks through a lip is dropped.
  `_set_runnel` cuts a gravel bed one block under the water with a current (`springs.mps`), the distance to water around it comes down, and the mouth goes to `VoxelWorld.springs` (safe water, `UnsafeWater`); the paths are kept in `WorldGenerator.cave_springs`.
- Water underground darkens like rock: the mesher shades water vertices the same way and the water shader reads the alpha as AO.
- Darkness (question 661): a block face gets daylight by how far across it is from a column open to the sky at its height: full within `lit_m`, none past `lit_m + fade_m`.
  The mesher works it out (`Caves.sky_input` on the main thread, `tops_from`, `sky_field` and `shade_vertices` on the worker) only near caves or player digging, and puts it in the vertex colour's alpha; `blocks.gdshader` uses it as ambient occlusion, so torches and fires still light the rock fully and the sun is kept out by the rock's shadows.
  A column's sky top is its generated ground, or lower where a player dug it open (`Caves.sky_top`; what stands above the ground, such as huts, doesn't darken).
  The eye's share (`Caves.eye_sky`, every 0.25 s from `main`) dims the ambient light on everything else (`WorldLighting.cave_sky`, `eye_dim`).
- Cave air (Block, question 664: steady like a cellar): `Caves.air_pull` (by the daylight share at head height) pulls the air toward `Cellars.earth_c` at the latitude: a warmth source "cave" for players, no wind chill deep in, and food in placed storage keeps as in a cellar.
  Caves already keep off rain (`Weather.exposed`).
- Cave sounds (asked for by Block, 2026-12-18): `Ambience` hears how deep in a cave the ear is from the same daylight share (`Ambience.cave_share`, from `Caves.eye_sky`, which `main` hands it); see `docs/design/options-and-sound.md`.
- Digging in a natural cave uses the mining cave-in rule (question 600; question 667 asks whether it should).
- Checks in `tests/smoke_caves.gd`.
- The great cavern (Block, 2026-12-30): one hand-shaped hall per world with a copper vein, carved after its region's caves; [the first winter](first-winter.md) has it.
