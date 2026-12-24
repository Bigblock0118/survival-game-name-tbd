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
- **Tides** (decided by Kyle, questions 2505 and 2456, 2026-12-23; first draft): the sea's surface falls and rises twice each time the moon goes round the sky, following the moon (`Sea.tide_m`, from `SkyLight.moon_phase`; `data/climate.json` "tides").
  The generated sea level is the highest tide; the surface stands up to 1 m below it at low water at full and new moon, and moves only 0.5 m about the middle at the half moons.
  The water's blocks don't change: `Sea.refresh` (with `Ice.refresh`) sets `VoxelWorld.tide_m`, the water shader lowers the sea's surface by it (the flow map's alpha marks the sea), and `Sea.surface_shift` lowers the surface that swimming, wading, wetness and breath read (`Swimming.surface_at`, `PlayerSurvival.water_depth`, `head_under`).
  So the shallow edge and the first metres of sea bed fall dry at low water.
  The top metre's cells that the tide has left count as dry for aiming (`VoxelRaycast.cast` with `tide`, so you aim at the bed, not at "Sea", and can't fill or drink there) and for animals (`Animals._water_at`): `Sea.water_left` (Kyle's report, 2026-12-23: crabs and seaweed sat on the dry flats and the aim still read "Sea").
  Where the sea is shallower than the tide's fall, the water shader draws no surface (`tide_left`), so no film of water lies on the dry flats.
  Sea animals the tide leaves go back to the water (`TideStrand`), and seaweed droops on the bed (`Sea.plant_lean`, `SeaweedDroop`; both in `docs/design/sea-life.md`).
  Still read from the blocks, as at high water: traps and weirs, items floating, footstep sounds, the map; Block chose that filling, drinking, traps and floating items follow the tide next (question 2457: filling and drinking follow it through aiming, traps and floating items are not built yet).
  Off in a fixed climate (tests).
- **Islands** (asked for by Kyle, 2026-12-23: "add islands", so boats have a reason later; first draft, questions 3510 to 3513 open).
  Most sea basins hold one to three islands (`Basins.islands_of`, from the seed alone): each 40 to 200 m round its middle (`ISLE_R_LO`, `ISLE_R_HI`), with bays and points (`isle_inside`, `ISLE_WOBBLE`), set well inside its basin's sheet so its shore keeps at least `ISLE_SHORE` (120 m) out from the mainland's.
  `seas_for` lists them beside the sheets as Vector4(x, z, radius, peak), the peak above 0 marking an island, and `sea_dist` joins them to the sea with a smooth maximum, so everything that asks where the sea is (the generator, `Sea.at`, ice, tides, the flow map) sees the island as land.
  The generator gives an island's ground its own height, whatever the sea bed under it: a level beach, then ground climbing to a lumpy top 3 to 16 m over the sea (`Basins.isle_rise`, `ISLE_PEAK_LO`, `ISLE_PEAK_HI`, never steeper than `ISLE_STEEP` of its radius); the sea round it shelves and deepens as off any shore.
  The beach lies level for its whole width, a block over the sea like the mainland's (`ISLE_BEACH`, 17 m, or `ISLE_BEACH_SHARE` of a small island's radius; decided by Kyle, 2026-12-23): half-block steps up a sloping sand beach threw zigzag bands of shadow whenever the sun was low.
  Trees and plants are placed as on the mainland round it; islands have no rivers, ponds or springs.
  The F6 panel's "To the nearest island" lands on the nearest island's beach (`Sea.nearest_island`); "To the nearest sea shore" keeps to the mainland (`sea_dist` with `with_isles` false).
  What makes an island worth the trip (Kyle, question 3510): seabird colonies first, then untouched game and old sites.
  Seabirds (Kyle, 2026-12-23: eider, gull and puffin; first draft on branch `claude/island-seabirds-1798059209`): they live only on islands (habitat `island`, `Animals.on_island`), in colonies, and lay eggs only in their nesting season (`lays` `months`); an eider leaves down beside each egg (`lays` `with`), and the puffin is away from mid summer to winter (species `months`).
  Their numbers and seasons are in `data/animals.json`; their design is in `docs/design/animals-hunting-traps.md`.
  Untouched game (Kyle, question 3510; same branch): with a player on an island, up to `spawn.island_mult` (1.5) times the usual animals spawn round them; red and roe deer, boar and aurochs (from the wildwood) live only on islands of `big_island_r` (120 m) or more (decided by Kyle, 2026-12-23: "lets keep it for larger islands"; `big_island_only`, `Basins.island_at`; a shoal's islets count as small islands), and so do wolves and bears (decided by Kyle, question 3516, 2026-12-23: "keep them off").
  Goats, sheep and beavers never spawn on any island (`spawn.no_island`, Kyle, 2026-12-24: "goats still spawn on the islands", "beavers"): they keep to the mainland hills and fresh water.
  Seabirds and the extra game keep to the islands out at sea, not a shoal's islets a wade from the beach (`Animals.on_island`; `on_any_island` takes the islets too).
  Old sites: an island of `island_min_r` (60 m) or more holds a whole old camp, every part, by `island_chance` (0.75; `Camps._island_sites`, data/discovery.json "camps"); the camp may stand anywhere inland, however far from the shore.
- **Not built:** sea fish and shore food, waves, boats, a sea look of its own for the water or the map, shore biomes (Block's plan in `docs/roadmap/biomes.md`).
- **Shoals** (asked for by Kyle, 2026-12-23: "shoals on the beach that have smaller islands that would be a cool base spot", "shoals beaches as well"; first draft, question 3517 open).
  Most sea basins have none to three shoals (`Basins.shoals_of`, from the seed alone, on stretches of shore no other sheet of sea comes near): a sandbank running out from the mainland's beach, winding a little and narrowing, to a small islet 45 to 110 m out, sometimes with one or two smaller islets further along it.
  The bank is a run of discs (`Vector4(x, z, radius, -1)` in `seas_for`, never a sheet of sea in `sea_dist`); `Basins.shoal_lift` gives how much it lifts the bed, and the generator brings the sea bed up to a wade deep (`SHALLOW_DEPTH`, 0.5 m) over sand there, so the bank lies bare at a low spring tide.
  The islets are small islands (`Vector4(x, z, radius, peak)`, 10 to 28 m round, 1 to 2.5 m high), joined into `sea_dist` like the far islands, so a sand beach runs round each and the mainland's own shore (`with_isles = false`) leaves them out.
- **Skerries and sea stacks** (asked for by Kyle, 2026-12-23; first draft, questions 3810 to 3812 open).
  `Basins.skerries_of` gives a sea basin none to two clusters of three to eight skerries (4 to 13 m round, 1 to 4.5 m high) 90 to 260 m off the shore, each cluster on a reef disc `Vector4(x, z, 85, -2)`, and none to three sea stacks (3 to 6 m round, 8 to 20 m tall) 18 to 55 m off it.
  They are islands whose w says the kind: `SKERRY_W` (100) plus the peak for a skerry, `STACK_W` (1000) plus the peak for a stack; `isle_rise` gives a skerry steep humps and a stack sheer sides, and they join the sea sharply (`sea_dist`'s blend is a third of their radius), so no beach forms round them.
  Seabirds nest on them too (decided by Kyle, question 3811, 2026-12-23: `Animals.on_island` takes them), and deer and boar keep off them like any small island.
  Seabird nests (Kyle, 2026-12-24: the nest and egg art of pull request 679): `eider_nest` (four eider eggs and a little down), `gull_nest` (three gull eggs) and `puffin_nest` (a burrow with one puffin egg) are plants with `where` "sea_island", placed on the dry land of the islands out at sea, skerries and stacks (`GenPlacement._seabird_isle`, as `Animals.on_island`); the birds lay their own eggs too (`eider_egg`, `gull_egg`, `puffin_egg`), which roast and boil into the shared cooked eggs.
  A nest holds eggs only in its nesting months (`months` "eggs", `gives_stage`; eider and gull mid spring to mid summer, puffin late spring to mid summer) and shows the art's empty nest the rest of the year and while its eggs come back after picking (`picked_keeps`); E out of season says when the birds lay (the plant's `unripe` words, `PlantGrowth.unripe_text`; question 3813).
  `Basins.rocky_isle` makes them bare rock (no soil, no beach, no clay); `Basins.reef_lift` brings the bed up to `REEF_DEPTH` (1 m) in patches round a cluster, over gravel.
- Field guide entry "The sea"; tests in `tests/smoke_sea.gd`; save version 52 (islands: 77, island life: 78, sea terrain: 79).
