# The sea (current design)

Asked for by Kyle (2026-12-23): rivers that lead to the ocean.
This is how it works now, a first draft built to Kyle's answers to questions 2450 (seas placed by the seed) and 2452 (a coast with beaches, widening river mouths, salt water) in `docs/questions/q2450-ocean-and-coasts.md`.
When a branch changes this system, it updates this file in the same pull request.

- **Sea basins.** Some of the 2 km drainage basins are sea (`Basins.is_sea`, from the seed alone, static so workers call it).
  Never the start basin or the eight round it (`SEA_FREE`); one basin two out from the start is always sea (`_near_sea`, its direction from the seed); the rest by a chance shared by groups of 3 by 3 basins (`SEA_GROUP`, `SEA_CUT`), so seas are several basins wide.
  About a sixth of the basins are sea (kept until a playtest, Block, question 2453, 2026-12-23).
- **Its shape.** A sea basin has no lake: `Basins.lake` gives its sheet of sea (centre at the basin's low point, 700 to 860 m radius).
  Two sea basins side by side are joined by a strait (a sheet of `SEA_LINK_R` between their centres).
  `Basins.seas_for(rect, seed)` lists the sheets near a chunk column and `Basins.sea_dist(sheets, x, z, seed)` gives the metres to the shore, below 0 out at sea: a smooth minimum over the sheets plus a wobble from the place and the seed (`SEA_WOBBLE`, up to 140 m) that makes bays and headlands.
  `Basins.sea_dist_at` is the same for one place on the main thread; the smoke test checks both agree.
- **The coast** (`WorldGenerator._column_data`, after the ponds).
  Within `SEA_COAST` (160 m) of the shore the land comes down to a block above the sea, never below the banks of a river or pond there (`keep`).
  A sand beach about 11 m wide (`BEACH_M`, `BEACH_VARY`) lies along it where the ground is within 3 blocks of the sea and isn't bare rock.
  Out from the shore the column is sea: water at `Basins.SEA_LEVEL` (14, below every lake), 0.5 m deep in the edge ring, then 1 m deepening to 6 m (`SEA_DEEP`) over 220 m (`SEA_SHELF`), on a bed of sand with gravel patches, with no current.
  Small ponds keep clear of the coast.
  Trees and the other generated things keep off the water as they do at a lake; no marsh plants are placed along the sea.
- **Rivers into the sea.** A lake beside a sea basin spills into it before any other neighbour (`Basins.drains_to`), and stands two blocks above it (`Basins.level_of`: `SEA_LEVEL` + 1 + its place in the chain).
  Its outflow, and the sea basin's own rivers, are cut off 80 m out from the shore (`_end_at_sea`, `SEA_IN`), come down to sea level before the shore (`_shore_index`), and carry `"mouth"`: the channel widens to 2.5 times its width over its last 120 m (`MOUTH_M`, `MOUTH_WIDE`; a half width per segment in the column generator).
  Where the sea is deeper than the river's bed the column is sea, so the channel fades out under the water.
  No ford is laid where a river widens.
  Other lakes are as before: chains that don't reach a sea end in closed lakes (Block, question 640); Block and Kyle have since agreed that most lakes should drain to the sea, with a few inland lakes staying closed (question 2451), not built yet.
- **Salt water** (`Sea`, `scripts/world/sea.gd`; `Salt`).
  `Sea.at(world, x, z)` says a column is out at sea and `Sea.shore_dist` gives the distance to the shore, both from the seed alone, so clients agree.
  Sea water can't be drunk (`Salt.refuse_drink(true)`); a container filled from it holds brine at `sea_salt_g_per_l` (35 g a litre, `data/survival.json` hydration liquids "brine"; a spring's is 80), which boils down to salt in a fired clay pot like any brine (question 2454).
  The crosshair box names it "Sea".
  `Sea.nearest_shore(world, from)` finds a place on the nearest beach; the F6 panel's "To the nearest sea shore" goes there (new worlds have random seeds, so the coast is somewhere else in each).
- **Ice** (decided by Kyle, question 2455, 2026-12-23): the sea stays open water in the cold, but for a strip within 40 m of the shore from 15 degrees north (`Sea.open_at_dist`, `Sea.ice_free`; `data/climate.json` winter `sea_ice_lat_deg`, `sea_ice_shore_m`).
  `Ice.thick_cm` gives no ice on open sea, and the water shader draws none there: the flow map is RGBA now, its alpha 0 over open sea and a half over the strip that can freeze (`ChunkRenderer._flow_column`).
  Kyle (2026-12-23): "sea water rarely completely freezes over, so make sure it does not do that".
  In that strip the ice is salt water's own (asked for by Kyle, 2026-12-23: the real freezing point, slow at -2 and faster the colder it is): `Snow`'s `sea_ice` series cools the sea to `sea_freeze_c` (-1.9) and grows ice by the degrees the air is below that, so it starts later and stays thinner than a pond's (`Ice.sea_cm`; the shader's `sea_ice_cm`).
  It follows fresh water's rule (`Snow._water_hour`: a cold spell before ice forms, melted by the sun and rain; Kyle, 2026-12-23, question 3150), counted from `sea_freeze_c` instead of 0.
  Kyle (2026-12-23): "only a chance for parts to freeze in the winter": sea ice is there only in winter (`Ice.sea_cm`, fading over the season's first and last tenth), and only along patches of that strip, about half its length (`sea_ice_share`).
  The water shader draws no ice where the flow map doesn't reach (a new one is still being made after a long jump): in Kyle's second try the sea looked frozen on arriving by the F6 jump, because the old map read as fresh water there.
- **Deeps** (asked for by Kyle, 2026-12-23): from 140 m out the bed drops up to 6 m more in places, 12 m at most (`SEA_HOLE`, `SEA_HOLE_FROM`, `SEA_HOLE_FULL`), which leaves the bed 2 m over bedrock; a deeper sea needs a lower world floor or a higher sea level.
- **Rivers into the sea lie at its level before the shore** (Kyle's report, 2026-12-23: a sea basin's own rivers ran out into the sea two and three blocks above it, a raised sheet of water held by walls of bed blocks): from its first point within `Basins.SEA_FLAT` (24 m) of the shore line a river's water is at the sea's level, and above that it climbs a block at most every `SEA_CLIMB` (2) points (`Basins._sea_flat_index`, `_levels`' `sea_from`); a waterfall stays above that point, and a lake's outflow into the sea comes down by the same point.
- **Tides** (decided by Kyle, questions 2505 and 2456, 2026-12-23; first draft): the sea's surface falls and rises twice each time the moon goes round the sky, following the moon (`Sea.tide_m`, from `SkyLight.moon_phase`; `data/climate.json` "tides").
  The generated sea level is the highest tide; the surface stands up to 1 m below it at low water at full and new moon, and moves only 0.5 m about the middle at the half moons.
  The water's blocks don't change: `Sea.refresh` (with `Ice.refresh`) sets `VoxelWorld.tide_m`, the water shader lowers the sea's surface by it (the flow map's alpha marks the sea), and `Sea.surface_shift` lowers the surface that swimming, wading, wetness and breath read (`Swimming.surface_at`, `PlayerSurvival.water_depth`, `head_under`).
  So the shallow edge and the first metres of sea bed fall dry at low water.
  The top metre's cells that the tide has left count as dry for aiming (`VoxelRaycast.cast` with `tide`, so you aim at the bed, not at "Sea", and can't fill or drink there) and for animals (`Animals._water_at`): `Sea.water_left` (Kyle's report, 2026-12-23: crabs and seaweed sat on the dry flats and the aim still read "Sea").
  Where the sea is shallower than the tide's fall, the water shader draws no surface (`tide_left`), so no film of water lies on the dry flats.
  The little water left near there thins to nothing (the surface's alpha and shine fade out from 0.14 m of water left down to that edge (`thin_fade_m`; at 0.3 the half-metre shallows went clear on a small ebb, which Kyle saw as a sea "way too clean looking and easy to see through", 2026-12-24)), so a shallow flat at low water shows its bed and not a pale sheet with square holes (Kyle, 2026-12-23: "broken sea", seen at night with the tide out).
  The flow map marks the sand within 2.5 m of the shore line as it marks the sea (`ChunkRenderer.SEA_EDGE_M`): the shader reads the map smoothed, and a "no tide" cell of sand beside the water left the sea's last row half lowered, sloping up to the beach (Kyle, 2026-12-24: "the water breaks still sometimes like this").
  What is left over the bed is counted over the wet columns at a corner only (the mesh's depth is a mean that counts the bank beside it as none), so the shore's half-block ring keeps its water drawn until it is really gone (Kyle, 2026-12-24: "water still is not covering half blocks", the aim box reading "Sea" over sand that showed none).
  The F3 screen has a tide line, how far the sea stands below high water and whether it rises or falls (`Sea.debug_line`; Kyle's time skips of half a day and a day landed on the same level, since high water comes about every 12 and a half hours).
  A river's last reach is never drawn down past 0.3 m of water (`river_keeps_m`), so a narrow stream still runs down its channel at low water instead of ending in a cut above a dry bed (Kyle, 2026-12-23: "broken when the tide goes out"); swimming and wading still go by `Sea.surface_shift`.
  A flow map built while land ahead is not made yet marks the sea there from the seed alone (`ChunkRenderer._flow_sea_ahead`), so the sea in land a player flies into falls with the tide at once and not only when the map is next built (Kyle, 2026-12-23: "it fixed after sitting there").
  Sea animals the tide leaves go back to the water (`TideStrand`), and seaweed droops on the bed (`Sea.plant_lean`, `SeaweedDroop`; both in `docs/design/sea-life.md`).
  Still read from the blocks, as at high water: traps and weirs, items floating, footstep sounds, the map; Block chose that filling, drinking, traps and floating items follow the tide next (question 2457: filling and drinking follow it through aiming, traps and floating items are not built yet).
  Off in a fixed climate (tests).
  The tide runs up a river's last reach (Kyle's report, 2026-12-23: at low water the river stood a step above the sea and ended in a wall of bed blocks at the shore line): fresh water at the sea's level within `Sea.TIDE_REACH` (12 m) of the shore takes a share of the tide, all of it at the shore line and none at the reach's end, which lies below the river's first step up (`Sea.tide_share`), in the flow map's alpha (192 to 255, `Sea.tide_alpha`) for the shader and in `Sea.surface_shift`.
  With the tide out the water's colour and clearness go by the depth that is left over the bed, not the high-water depth (Kyle, 2026-12-23: a film of water on the flats was drawn in deep water's flat colour).
- **Rock shelves and tide pools** (asked for by Kyle, 2026-12-24, question 4957, "all recommended"; first draft on branch `claude/tide-pools-1798114536` (pull request 810)): about 30% of the low coast, in stretches about 100 m long, is bare rock instead of a sand beach (`TidePools`, `scripts/world/tide_pools.gd`, from the seed alone; `TidePools.shelf`, laid in `WorldGenerator._column_data` with the coast).
  Its seaward part, out to 6 m, is rock a metre under high water, bared by the low spring tides (a whole block: there is no rock bed half state); its landward part, 9 m in, is rock at high water, level with the sea at the top of the tide.
  A river mouth keeps its own bed and banks through a shelf.
  Pools 1 to 2.2 m round and a metre deep lie in the landward part, 4.5 to 8.5 m in from the shore line (`TidePools.pool_depth`): far enough in that the shore cells the flow map marks as sea (`ChunkRenderer.SEA_EDGE_M`), read smoothed by the shader, don't lower them.
  A pool keeps its water whatever the tide: the flow map marks it still (alpha 255) and `Sea.surface_shift` gives it no shift; its water is sea water (`Salt.is_brine_water`, `strength_at`, `TidePools.at`).
  Bladderwrack, shore crabs and sea lettuce grow in the pools too (a plant's `pools` density in `data/plants.json`, `GenPlacement._place_pools`).
  Generation changes, so the save version is 84.
- **Low sea cliffs and sea caves** (asked for by Kyle, 2026-12-24, question 4957: "sea caves in sea cliffs whose mouths the high tide floods"; low cliffs on the rocky shore were the coordinator's pick for Kyle while he was away, recommended so that caves and bird cliffs (question 4956) have cliffs near the start, not yet seen by Kyle; first draft on branch `claude/tide-pools-1798114536` (pull request 810)): about 40% of the rocky shore (`TidePools.cliff_h`, a second noise over 64 m) is a cliff 5 to 12 m over high water instead of a shelf, lower at its ends, where it becomes a shelf again.
  Across it: a foot ledge of bare rock at high water within 1 m of the shore line, then the face, its top level for 14 m, then falling 0.25 m a metre till it meets the land behind (`TidePools.cliff_ground`); its lip is bare rock for 4 m.
  The sea at its foot is 2 m deep, over rock; no tide pools on a cliff; a cliff fades out near rivers, streams and ponds (8 to 30 m), so river mouths keep their banks.
  Sea caves (`Caves._sea_caves`, numbers in `data/caves.json` `sea_caves`): up to three a region, 48 m apart, cut level into a cliff's foot from the sea, 8 to 18 m long (as far as the rock stands 5 blocks over high water) and 3 blocks high, narrowing inside.
  Their floor lies at high water and holds a block of sea water (`Caves._sea_water`, the cave pool table); a mouth cut down through the foot ledge takes the sea's water.
  The flow map marks a cliff's ground as the sea, so a cave's water takes the whole tide out to its walls: flooded at high water, bared at low (`Sea.surface_shift`, `TidePools.cave_sea`); it is salt.
  The carving's rule of keeping clear of water (`water_clear_m`) gives way on a cliff, so the caves can open at the shore.
- **Not built:** sea fish and shore food, waves, boats, a sea look of its own for the water or the map, shore biomes (Block's plan in `docs/roadmap/biomes.md`).
- Field guide entry "The sea"; tests in `tests/smoke_sea.gd`; save version 76.
