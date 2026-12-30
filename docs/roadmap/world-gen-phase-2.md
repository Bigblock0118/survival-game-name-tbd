# World generation, phase 2 (Block, questions 32, 34, 36, 52; started 2026-12-17)

Part of the plan in `ROADMAP.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. Record decisions, status and partly built work for this part of the plan here.

## Status

- **World gen 2** (moved from the status table in `ROADMAP.md`, 2026-12-18): Step 1, the 1024 m map in 512 m regions: first draft built (PR 129, merged). Step 2, chunk streaming (drawing and simulation around players): first draft built (PR 134). Step 3 groundwork, terrain filled per chunk column on demand and far untouched terrain dropped: first draft built (PR 143). Generated entities per chunk column and folded, faulted geology with sandstone, shale and copper ore: first draft built (PR 152). Regions built on demand as players come near: first draft on main (PR 156). The endless map and latitude are on main too. Drainage basins (~2 km, question 161): first draft on main (PR 223). Lake outflows and co-op sync of dam pools: first draft on `claude/worldgen-outflows`. Next: seasons and weather are their own thread (see "World generation, phase 2")

## Plan

Henry asked for it to start once M5's core was on main.
The order (planned by Claude in the "Build world generation phase 2" thread, each step its own pull request; the steps that touch `voxel_world.gd` or `world_generator.gd` go one after another):

1. **A 1024 m map (question 32).
   Built, first draft, on `claude/project-thread-6pfnuw`.** The map is 1024 × 128 × 1024 blocks, still generated and meshed whole at startup.
   The generator lays the map out in 512 m regions (`WorldGenerator.REGION`), the unit the endless map will grow by: every region column has its own river running north to south (the first one is the phase 1 river; beyond the first region it drops a block every 256 m instead of 128, so far valleys stay shallow), and every region has its own three streams with springs, four limestone outcrops (kept clear of water) and three fords on its river, all from the seed.
   Region (0, 0) keeps the phase 1 layout, so the start area looks as before (generated entity ids still change, so save version 22).
   Fords now keep clear of stream mouths.
   Measured on the 4-thread cloud test machine: generation about 7 s (was 3.6 s), startup meshing about 5 s (was 1.3 s), about 4 million terrain triangles in 7,000 chunk meshes (was 1 million), static memory about 965 MB (was 350 MB), and the headless camera sweep's 1% low frame rate dropped from 35 to 13 FPS.
   Chunk streaming (step 2) is what brings these back down.
   The co-op host's entity sweep takes about 4 s to cover the map's ~27,000 entities (was about 1 s).
2. **Chunk streaming (question 34). Drawing and simulation built, first draft, on `claude/worldgen-streaming`.**
   - **Drawing:** chunk meshes are made only within the view distance (plus 32 m) of the local player, nearest first, and freed 48 m beyond that (`ChunkRenderer.focus_node`, `stream_around`); an edit out of range is meshed when the player comes back.
     Trees, plants and items on the ground are drawn in 64 m tiles (`EntityViews.TILE`): only tiles in view are built, a few a frame, a change redraws only its own tile, and tiles left behind are freed with their trees' cached parts.
   - **Simulation:** the curing pass (curing, spoilage, racks, traps, storage, plants and the rest of `Gathering.cure_all`) and floating items run only in the active area, 64 m cells within 192 m of any player (`ActiveArea`).
     A cell that falls out of range remembers the curing clock it was last stepped at (`cell_cured`, against `cure_total`, both saved) and catches up on every hour it missed when a player comes near again.
     A cell never stepped before starts from the current pass (only untouched generated things lie there).
     Old game trails are laid cell by cell as players first come near (`seeded_cells`), not for the whole map at once.
     Every entity type is indexed (`EntityManager.of_type` no longer scans every entity), and the bee checks look only nearby.
     Since the repository review (2026-12-18, asked for by Block): the curing pass is spread over frames (every 5 s it marks the hours each cell owes; `Gathering.cure_some` steps three cells a frame instead of all of them in one 20 ms frame), cold empty fire pits are not stepped (`Fires.idle`), and co-op sends each client only the animals within 256 m, packed and split so no packet goes over the network's MTU.
   - **Measured** (same machine as step 1): startup meshing 0.6 s instead of 5 s, about 840 chunk meshes and 0.48 million triangles instead of 7,000 and 4 million, static memory about 420 MB instead of 965 MB, and the benchmark sweep's 1% low 39 to 49 FPS instead of 13 (35 on the 512 m map).
     The first trail laying after loading takes about 0.3 s instead of 4 s.
   - **Not yet streamed (moved to step 3):** generated entities are still one global list made at startup with ids 1..N; co-op joins still send the whole map's edits.
3. **The endless map and geology (question 36).** Regions are made on demand with no map edge; rivers carry on across region borders; rock layers and ore bodies are folded and faulted, joining seamlessly from chunk to chunk; latitude climates.
   Block answered questions 160 to 162 (2026-12-17): latitude runs about 5 km each way, rivers stay in 512 m strips first and then become ~2 km drainage basins, and sandstone, shale and copper ore come now with the folding.
   - **Groundwork built, first draft, on `claude/worldgen-endless` (stacked on step 2):** the generator's data per column (surface height, water distance, current, soil, water surface) is kept per chunk column (`VoxelWorld.columns`) and read only through `gen_height`, `wdist`, `flow_at` and `soil_at`.
     Generating a world now makes only that data, the water network and the entities; a chunk column's blocks are filled from the data the first time anything reads or writes it (`ChunkData.pending`, `VoxelWorld._fill`), or on all threads for the area around the player at startup (`prefill`), and the renderer fills at most 2 columns a frame (`ChunkRenderer.FILL_BUDGET`).
     Placement reads `WorldGenerator.gen_block` instead of blocks, and erratic boulders are kept as spans (`VoxelWorld.erratics`) written when their column fills, so the world is exactly as before (same blocks and entities, checked by hashing the whole map).
     Columns no player has changed are dropped again when they are further than `keep_m` (384 m, or the view distance plus 160 m) from every player (`unload_far`, every 5 s from the authority).
     Measured on the 4-thread cloud machine: generation 4.1 s instead of 7.5 s, startup to the first frame about 5.1 s instead of 8.0 s, static memory 451 MB instead of 481 MB, the sweep's 1% low 31 FPS instead of 36 (filling columns as the camera moves; filling them on worker threads in the background is a later step).
   - **Next:** chunks and column data kept in dictionaries by coordinate instead of one array for the whole map, then generated entities placed and numbered per chunk column (stable ids from the column, so saves and co-op keep working as columns come and go), then regions made on demand with no map edge.
   - **Generated entities per chunk column, first draft, on `claude/worldgen-endless-map`:** trees, sticks, cobbles, chert, plants and dead fallen logs are placed column by column (`WorldGenerator.entities_for_column`), each from the seed and the column data around it alone, with ids from the column (`GeneratedEntities.id_for`: above `GEN_BASE`, so a column's entities get the same ids whenever it is generated; ids the player's own entities take stay below it).
     Trees are placed once per column and shared with the columns around (`_trees_of_column`), and each plant clump once per parent cell (`_clump_cache`).
     Camps were still found over the whole map then (now per region, below).
     Save version 27.
     Placement takes about 4.8 s for the 1024 m map (was 2 s as one pass; making regions on demand is what cuts it back).
   - **Geology, first draft, on `claude/worldgen-endless-map` (Block, questions 36 and 162):** `Geology` (`scripts/world/geology.gd`) gives the rock under the soil: granite at the bottom, then beds of sandstone, shale and limestone with chert, folded into long waves (about 9 blocks up and down over 300 m) and broken by one fault in each 512 m region (the far side dropped or raised 4 to 9 blocks, dying out within 150 m, so it never crosses a region edge and columns join seamlessly).
     Copper ore (malachite-stained rock) lies in the sandstone and shale along fault planes and at the sandstone-shale contact.
     No erosion: the ground's shape doesn't follow the rock, so the new rocks show where soil is thin or bare and when digging down.
     New blocks `sandstone`, `shale`, `copper_ore` and their rubble (in the identity palette), items `sandstone_rubble`, `shale_rubble` and `copper_ore` with icons and textures (generator `geology.py`, `icons_geo.py`; preview shown to Block).
     Maps count any stone as rock.
     Checks in `tests/smoke_geology.gd`.
   - **Regions on demand, first draft, on main (PR 156):** chunks are kept in a dictionary by position (`VoxelWorld.chunks`, made when first touched; `all_chunks()`), and each 512 m region's column data, erratics, entities and camps are made only when a player comes within `keep_m` + 128 m of it (`WorldGenerator.build_region`, `VoxelWorld.ensure_regions_near` from the authority, and before any fill of a column in a region not built yet).
     A new world builds the regions around the spawn (`generate(seed, threaded, near)`).
     Building a region emits `region_built`; `GeneratedEntities.add_region` adds its entities (`EntityManager.add_generated`, drawn by `EntityViews`, not sent by `NetSync`, since every peer makes them from the seed) and applies saved changes kept for it (`gen_pending`), so a save keeps changes to regions not built yet.
     Camps are found per region (`Camps.place_region`; the first camp stays near the spawn), and so are rock carvings (`Carvings.place_region`, once the region is built; region (0, 0)'s four outcrops always get one).
     A region builds the same whatever order regions come in (checked against a world made all at once in `tests/smoke_regions.gd`).
     Save version 28.
     The map is still 1024 m (4 regions), so nothing is saved yet: building a region takes about 2 s on the main thread, a hitch to move onto worker threads later.
   - **The map past its first 1024 m, first draft, on `claude/worldgen-no-edge` (stacked on `claude/worldgen-regions`; Block, questions 160 and 164):** a new game opens 16 regions (about 8 km) on every side of the start (`VoxelWorld.set_span`, `WorldGenerator.SPAN_REGIONS`), west and north of it too, so coordinates go negative (`min_blocks`, `in_map_xz`, `in_map_column`; code uses `floori` and `>>`, never `int()` or `/`, on positions).
     The water network is laid out per region (`_streams_of`, `_fords_of`, `_ponds_of`, `_outcrops_of`), salted by stable keys.
     Rivers keep running south for ever: past the first map they drop a block every 640 m (`RIVER_STEP_OUT`) and the land and rock beds tilt with them (`WorldGenerator.tilt`, since replaced by drainage basins below), rising to the north, so valleys keep their depth and rivers stay above the map floor out to the span's ends.
     The water current map is a 1024 m window that follows the player (`ChunkRenderer.FLOW_WIN`), tall grass shade is worked out per chunk column, and saves keep the span.
     Latitude (`WorldGenerator.latitude_deg`, degrees north of the start band, 5 a km, 0 in the middle of the first map) runs about 5 km each way and holds at its ends beyond that; the seasons thread's `Climate.latitude_at` reads it.
     Changed on pull request 910 (Block, 2026-12-26, questions 91000 to 91006; `docs/roadmap/far-world.md`): 128 regions (65,536 blocks) on every side, and the latitude in three bands, rising from 0 to 6 degrees across the first 10,000 blocks each way (question 91007), 10 degrees for the next 30,000 and 25 beyond.
     Save version 29.
     Tests in `tests/smoke_map_span.gd`.
   - **Faster region building, first draft, on `claude/worldgen-threaded-regions` (chosen by Block, 2026-12-17, as the next step):** a region took about 2.3 s on the main thread (0.7 s of column data, 1.6 s placing its trees, plants and things) plus up to 0.3 s finding rock carvings, a pause each time a player came near new land.
     Now regions within `keep_m` + 512 m (320 m until question 3450) of a player are queued nearest first (`VoxelWorld.queue_regions_near`, every 5 s from the authority) and made a little each frame (`VoxelWorld.step_regions`, 3 ms a frame, `GameAuthority.REGION_BUDGET_MS`): the column data on worker threads without waiting (`WorldGenerator.start_region`), then the entities a few chunk columns a frame (`step_job`), then one outcrop's carvings a frame.
     A region made this way is exactly the one made at once (checked).
     If a player gets within `keep_m` + 128 m, or anything touches a column of it, before it is done, it is finished at once as before.
     `surface_block_y` skips chunks of only air.
     Measured on the 4-thread cloud machine: about 740 frames of at most 3 ms for a region, with a few frames of 10 to 30 ms (starting the workers, handing over the column data, the carvings), instead of one 2.5 s pause.
   - **Flowing water ready for waterwheels, first draft, on `claude/worldgen-water-power` (asked for by Block, 2026-12-18: set up flowing water so waterwheels plug in easily later):** `WaterPower` (`scripts/world/water_power.gd`, static, read-only) is the one query for running water: `sample` (running, still or none; surface, depth, current speed and direction, and the surface's fall per metre, measured along the channel), `discharge_m3s` (the whole channel's flow through a column) and `wheel_power_w` (watts for an undershot wheel dipped in the current, or a breastshot or overshot wheel given a head of fall by a dam or race).
     Numbers in `data/survival.json` "water" "power".
     Panning and sluices (copper thread) and later mills and waterwheels read it; windmills (seasons thread) follow the same shape.
     `VoxelWorld.water_surface` gives the generator's water top.
     Still to do for waterwheels: water the player lets into a dug race has no current yet (only the river and streams do), and the current follows the seasons and rain through `WaterPower.flow_mult` while levels stay (Block, question 166: spring melt fastest, summer slowest, rain raises it; 1 in a fixed climate).
   - **Dams, first draft, on `claude/worldgen-dams` (asked for by Block, 2026-12-18: dam mechanics to go with waterwheels; Block chose real pools behind a closed dam):** anything solid the player builds across running water (dirt, sod, stones, laid blocks) is a dam once it closes the channel from bank to bank.
     The water behind it rises a block every 20 game minutes up to the dam's lowest point or a low bank, stands still as a pool and spills over there; take a block out and the pool drains back a block at a time until the stream runs at its old level (`Dams`, `scripts/world/dams.gd`; pools in the authority's `dams`, saved; numbers in `data/survival.json` "water" "dams").
     **Bypass trenches**, first draft on main (pull request 924). Water that flows into a new trench before the dam check no longer seals the trench. The smoke test also checks a notch, repairs and a second dam downstream.
     Decided by Block (2026-12-27, questions 92401 and 92402): while a closed dam's pool fills, the stream below keeps its level but its current and wheel power drop until the pool spills; log walls and fitted stone can both be started underwater on a solid bed. First draft on branch `codex/dam-flow-188` (draft pull request 972).
     A pool is a flood at one height through open air from just above the water: if it meets a drop it can't rise, and the drops are where it spills.
     The pool's surface and still current are kept over the generator's in `VoxelWorld.water_over` (so `water_surface`, `flow_at` and swimming see it, also after a column reloads).
     A spill is white water (`VoxelWorld.spill_at`, for the water look) with a head of fall and the stream's flow over it (`spill_info`), which `WaterPower.wheel_power_w` uses for a breastshot or overshot wheel beside it.
     `VoxelWorld.flow_changed(rect)` and `flow_version` tell the water look the water changed.
     Clients mirror pools and spills through the dam records (see co-op sync below).
     Water let out of a pool still does not run down a dug race with a current.
   - **Beaver dams, first draft, on main (PR 196; held for phase 2 by Block, 2026-12-17; Block said start them, 2026-12-18):** as a region is made, each of its streams has a chance (0.6) of a beaver dam where it runs narrow (at most 6 blocks of water) through lowland forest, away from its spring and mouth, off the stream's steps, and where the pond would hold (a flood over the column data, `BeaverDams._holds`).
     The dam is a wall of `beaver_dam` blocks (sticks and mud, new art) across the channel to a block above the water; the lodge, a 2 x 2 mound of the same, sits on the bank upstream.
     Like the camps' lean-tos they are stamped onto columns as they fill (`BeaverDams.stamp` from `VoxelWorld._finish_fill`, chunks left unmodified) and found again from the seed (sites in the world's meta); the pond is a real dam pool (`Dams.settle_new` fills it to the dam's top at once, from `VoxelWorld.dam_seeds`), so it spills and gives a wheel its head like a player's dam, and drains when the dam is pulled apart.
     A dam block breaks into `beaver_dam_debris`, which gives sticks.
     Beavers (`near_lodge`) spawn around the nearest lodge.
     Numbers in `data/survival.json` "water" "dams" "beaver"; field guide entry "Dams and beaver ponds" (also covers player dams).
     Save VERSION 33 (generated worlds change).
     Not yet: beavers don't build or mend dams, fell trees or swim to the lodge; no guide picture yet.
   - **Drainage basins, first draft, on main (PR 223; Block, question 161; Block said go ahead, 2026-12-18):** past the first 1024 m the land is laid out in drainage basins 2 km across (`Basins`, `scripts/world/basins.gd`, static: cell `CELL` from `ORIGIN`, so basin (0, 0) is the square round the first map).
     Each basin has a lake at its low point (`Basins.lake`, in the middle fifth of its cell, 60-110 m across with a lobed shore, `WorldGenerator.pond_r`), and the ground rises from it a block every 300 m (`SLOPE_M`) up to the ridges between basins (`Basins.tilt_at`: the lowest of the cones of the basins around; workers use `cones_for` / `tilt_from`).
     This replaces the old north-south tilt (`WorldGenerator.tilt` is gone; `natural_height` takes the tilt, and Geology's rock beds follow it).
     Each basin gets 3 to 5 rivers rising at springs below its ridges and running in any direction into its lake, each with 2 or 3 streams joining it (`Basins.layout`, cached per basin by `WorldGenerator._basin`; channels are polylines with a water level per point that never rises downstream, rising a block at most every 64 m for rivers and 22 m for streams while the ground beside is higher), and fords with gravel bars and cobbles on the rivers.
     The first 1024 m map keeps its layout exactly (no tilt inside it, `WorldGenerator.in_first_map`): its two rivers rise at springs just north of it and run on south of it into the start basin's lake, with a river down each side joining them.
     Springs, bank cobbles, sandstone slabs at fords (`GroundStone.place_basin_slabs`) and beaver dam sites (`BeaverDams.place_region` also tries basin streams) follow the channels.
     Save VERSION 34 (generated worlds outside the first map change).
     Tests in `tests/smoke_basins.gd`; `tests/smoke_map_span.gd` updated.
     Not yet (deltas and waterfalls have since been built): ponds and lakes don't freeze differently by size.
   - **Lake outflows, first draft, on `claude/worldgen-outflows` (Block said to start them, 2026-12-18):** a lake spills into the next valley.
     Each basin has a drainage potential from the seed (`Basins.potential`); its lake spills into the side neighbour with the lowest potential if that is lower than its own (`Basins.drains_to`), so chains of lakes end in closed lakes and never loop (about a third of lakes stay closed).
     The start basin neither spills nor takes another basin's water, so the first map's rivers are unchanged.
     The outflow's course (`Basins.outflow_path`, cached per seed) is a search over a 40 m grid in the two basins' cells that makes ground above the lake dear, so it winds round the hills and over the lowest saddle; a lake stays closed when every way would cut more than 22 m (`OUT_CUT`) through its ridge.
     It is a river channel in the spilling basin's layout (`"outflow"`: the basin it runs to), wider than the others (5 m half width, 26 m valley), from inside one lake into the other, falling a block at a time spread evenly along the way, with no spring and no streams of its own.
     A river into a lake lies at that lake's level from 24 m before its shore, and its current dies away out in the lake (Kyle's "broken river" report, 2026-12-28; first draft on main (pull request 1081); before, it stood a block above the lake as a wall of water).
     Lakes step down along each chain so outflows really fall (decided by Block, question 641, 2026-12-18): a closed lake sits at level 16 (`SINK_LEVEL`) and each lake spilling into it a block higher, up to 4 blocks (`CHAIN_MAX`; the top of a longer chain runs level), worked out by `Basins.level_of` following `Basins.spills_to` (no outflow when every way over the ridge is too high).
     Neither basin radiates a river within about 35 degrees of an outflow or inflow (`OUT_GAP`), and the receiving basin keeps its streams' springs off the inflow (`"avoid"` in its layout).
     Save VERSION 35 (generated worlds outside the first map change).
     Tests in `tests/smoke_basins.gd` (`_outflows`).
     Some lakes stay closed (decided by Block, question 640, 2026-12-18).
     The start lake stays closed (decided by Block, question 642, 2026-12-18).
   - **Waterfalls, first draft, on `claude/worldgen-outflows` (asked for by Block, 2026-12-18: they generate naturally in some places, easy to find but not extremely common):** about one basin river in four (`Basins.FALL_CHANCE`) may get a waterfall, where it first comes down off ground high enough, away from its spring and mouth.
     The water drops 3 to 6 blocks at once (`FALL_MIN`, `FALL_MAX`), only where the natural banks stand above the raised water for 6 points (48 m) upstream (`Basins._levels`, `_banks_above`), so falls sit at natural ledges at the edge of the hills; the seed gives about 0.8 a basin.
     Just below the lip the water stands to the top of the fall for about a metre (`WorldGenerator._column_data` "curtain"), so a sheet of water covers the whole drop.
     Each channel lists its falls (`"falls"`: point index, drop); `WorldGenerator._note_falls` puts the columns across the drop in `VoxelWorld.falls` (read by `spill_at` / `spill_info` like a dam's spill: white water in the water look, and the head of fall for an overshot wheel, on the river's own water) and one spot per fall in `VoxelWorld.fall_spots`.
     A waterfall roars (`waterfall.wav` from `tools/audio/make_ambient.py`, `Ambience` bed "falls", `data/sound.json` "water" `falls_*`): full within 10 m and heard out to 110 m, caption "Waterfall", so a player can find one by ear.
     Tests in `tests/smoke_basins.gd` (`_waterfalls`) and `tests/smoke_options_sound.gd`.
     In-game preview `previews/worldgen/waterfall_ingame_v1.png` (shot script `previews/worldgen/_shot_falls.gd`, env PX PZ).
     The banks beside the sheet stand at the fall's top for 1.5 m past the lip, so the sheet pours from a notch in the ledge (asked for by Block, 2026-12-19: no gaps in waterfalls; see `docs/roadmap/water-edges.md`).
     Not yet: falls only on basin rivers (none in the first map).
     Decided by Kyle (2026-12-19): keep how common falls are (question 643), and dig a deeper plunge pool below each fall with spray and mist at its foot (question 644; built 2026-12-20, see `docs/roadmap/water-edges.md`).
   - **Co-op sync of dam pools, first draft, on `claude/worldgen-outflows`:** the pools behind dams (player dams and beaver ponds) and their spills are part of the shared state clients mirror (`NetSync` key "dams", checked every second, sent when changed; `Dams.mirror` gives the old pools' columns back to the generator's water, rebuilds the host's pools and spills, and tells the water look).
     Tests in `tests/smoke_dams.gd`.
   - **Next:** deltas and waterfalls, or freezing by lake size, if wanted.
4. **Seasons and weather (question 52).** Moved to its own thread, "Add seasons and weather", by Block (2026-12-17). 28-day seasons, each about 3 months (Block), with rain and snow; plants follow the seasons (question 66); rain delays grass drying (question 24) and puts out torches (question 15); cellar temperatures follow the seasons; shelters even out the inside temperature (question 89).
   Latitude reaches it through `Climate.latitude_at(world, pos)` (degrees north of the start band), which step 3 fills in.
   **First draft built** on `claude/project-thread-obp08i` (PR 144; see "Seasons and weather, built").
- **Beaver dams** (held for phase 2 by Block, 2026-12-17): first draft on main (PR 196; see above).
