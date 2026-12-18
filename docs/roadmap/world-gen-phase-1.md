# World generation, phase 1 (decided by Block, 2026-12-16)

Part of the plan in `ROADMAP.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. Record decisions, status and partly built work for this part of the plan here.

## Status

- **World gen 1** (moved from the status table in `ROADMAP.md`, 2026-12-18): First draft built: 512 m map, biome layers, a river with 3 streams and ponds; generated entities saved as changes only

## Plan

Comes after M4 and before M4.1 (decided by Block), so fish, traps and the first animals get real water and distinct habitats, and the dugout canoe gets larger water.
The details below are a first-draft plan; the open choices are under "Open questions" (32–34).

- **Why now:** the world is a fixed 256 × 64 × 256 m map, fully in memory and generated at startup, with no chunk streaming.
  The generator is built around one valley: one stream, one limestone outcrop and one water level everywhere (`WATER_LEVEL`), and water never flows.
  The many new plants, trees and materials need more room and more kinds of place to grow.
- **Biome layers:** large-scale noise for moisture and elevation picks forest (oak and birch lowland, pine and spruce higher up), open plains and meadows, and hills, with a taller map for the hills.
  Plants, trees, stones and deadfall are placed by biome through the existing `where` rules in `data/plants.json`, extended with the new biomes.
- **Water:** several streams that join into a river, and ponds in hollows.
  Each river reach and pond has its own still water level; a river drops in steps (riffles, small falls) instead of using one global level.
  Moving water and swimming were added to this phase by Block (see below).
  Cattails, fish traps and leisters use the new shallows and pools.
- **Size:** about 512 × 512 m to start, still fully in memory (about 32 MB of blocks at one byte each), which suits the RTX 2060 / 16 GB target.
  Block chose 1024 × 1024 m (2026-12-17; question 32): built in world generation phase 2, step 1 (see below).
- **Saves:** today every generated tree, plant and stick is saved in full, so saves grow with the map.
  Generated entities are rebuilt from the seed like chunks, and only changed or removed ones are saved.
  The save format changes, so `SaveSystem.VERSION` is bumped.
- **Uses today's blocks only.** New ground types (peat, mud, sandstone, river cobbles) wait for the block storage rework (question 13).
- **Built (first draft, asked for by Block, 2026-12-16):** the map is 512 × 128 × 512 blocks.
  Hills come from a low-frequency mask, with ridges, thinner soil, bare rock on the highest ridges and mostly pine and spruce; open plains keep only a few lone trees; lowland forest is oak and birch.
  A river crosses the map from north to south (about 10 m wide, up to 3 deep), dropping a block every 128 m; three streams run in from the map edges and join it, each rising upstream a block at a time where the ground allows, so water always runs downhill and small falls mark the steps.
  Ponds (seven on the test seed) sit in low hollows away from running water, with clay or sand beds.
  Valleys keep the ground at least a block above each water level, so still water never stands beside open air.
  There are four limestone outcrops with chert (the original one is unchanged).
  Hammerstones lie along the river and every stream, cattails grow in any water a block deep, and the plant `where` rules (valley, meadow, stream edge, forest) now measure distance to the nearest water of any kind (`VoxelWorld.water_dist`).
  Generated entities get ids 1..N from the generator; saves keep only the ones the player changed or removed (`GeneratedEntities`), save version 9.
  Sizes, widths and counts are first-draft choices, open to change; questions 32 and 33 stay open for tuning.
- **Moving water and swimming (asked for by Block, 2026-12-16; built, first draft):** numbers in the `water` section of `data/survival.json`.
  - **Currents:** the river and streams flow downhill (the generator stores a current per column, `VoxelWorld.water_flow`); ponds are still.
    The current carries a swimmer along, and a wader feels part of it.
    Ripples on the water surface drift with the current (`water.gdshader`, fed a flow map of the world).
  - **Swimming (`Swimming`):** in water deeper than your chest, or with nothing underfoot, you float with your chest at the surface and swim slower than you walk; Space swims up, Ctrl dives.
    Space while pushing against a bank, chest at the surface, pulls you out (also while wading at a bank too high to step up).
  - **Water fills holes (`WaterFlow`):** an empty block beside water or under it fills half a game minute later, so trenches from the river flood along their length and pits beside a pond fill.
    Water never rises above its level, only ground the player opened up fills (never natural air over a lower reach), and sources never run dry.
  - **Breath and drowning:** with your head under water, breath runs down over 20 game minutes (about 40 real seconds) and comes back in 3 in the air; with none left for 4 game minutes you drown.
    A Breath bar shows while it's short.
  - **Floating items (`FloatingItems`):** items made only of wood or fibre float up and drift with the current until a bank stops them; stone, earth and food sink.
  - **Block gravity (asked for by Block):** goes with M5 building and beam supports (handled there).
    Water fills any gap beside it that falling blocks leave, through the same edit hook.
  - All numbers are first-draft choices, open to change.
- **World details (asked for by Block, 2026-12-16; Block chose all five from Claude's list):**
  - **Cold water chills you (built, first draft):** in water you lose core heat for every degree your skin (33 °C) is above the water (8 °C), scaled by how deep you stand, on top of the air's cooling: about 3.8 °C an hour fully in before work and shivering, so a long swim brings on hypothermia within the hour.
    Wading ankle-deep costs little.
    Numbers in the `water` section of `data/survival.json` (`water_c`, `skin_c`, `cool_per_c_hour`).
  - **Fords and gravel bars (built, first draft):** three places along the river (away from its steps) where it runs knee-deep all the way across over a gravel bed, with dry gravel bars on both banks and cobbles (hammerstones) piled on them.
  - **Marsh edges around ponds (built, first draft):** reeds, rushes and sphagnum moss grow on the low wet grass or clay in a ring up to 6 m beyond every pond and spring pool, thicker close to the water; cattails also stand in the pond shallows.
    E gathers reeds and rushes (4 a stand) and sphagnum (2 a patch); they grow back over 6, 4 and 8 game days.
    They are new items with icons and plant sprites; their uses come with M5 building and the health system (see "More wild plants" under M4).
  - **Springs in the hills (built, first draft):** every stream starts at a spring, a small pool up in the hills, so clean water is close to the high ground.
  - **Unsafe water (decided by Block; built, first draft; question 37 answered by Block, 2026-12-16):** each sip of still pond water, straight from the pond or from a container filled there, has a small chance (3%) to upset your stomach for 6 game hours, costing health (about 30 in all, down to Unwell), water and food, and health doesn't recover meanwhile.
    Springs, the river and streams are safe, and water near running water counts as running.
    Boiling a pot or tub of pond water makes it safe; topping up pond water with clean water doesn't.
    Rules in `UnsafeWater`, numbers in `survival.json` `water.unsafe`.
- **Later phases (placed by Block, 2026-12-17, question 34: chunk streaming right after M5 with phase 2, caves with M8 mining):**
  - **Phase 2, chunk streaming:** generate, mesh and unload chunks around players, keeping edited ones, for maps of a kilometre or more and the deferred latitude-based climates.
    Brown bear, lynx, elk and aurochs come with it (see "Later wild animals" under M4.1; decided by Block).
    Built on the block storage rework, which lands first (decided by Block, 2026-12-16), since both change the chunk, save and mesher code; both before M5.
    Chunks stay 16³ with `Vector3i` keys, unmodified chunks are regenerated from the seed, and the generator keeps writing raw bytes per chunk column from static worker-thread code (agreed with the world generation plan).
  - **Seasons and latitude climates (decided by Block, 2026-12-16, from his features document):** they arrive with phase 2 (chunk streaming and latitude climates); the first draft of seasons and weather is built (see "Seasons and weather, built" below); latitude climates come with the endless map.
    - Seasons cycle spring, summer, autumn, winter.
      The start is a temperate region in early spring: nights above freezing but still cold enough to be dangerous.
    - Latitude matters: winters get colder going north, up to arctic conditions; going south gets hotter, up to desert or tropics.
    - Temperature, precipitation, day length, plant growth, animal activity and available resources all follow the season and the player's latitude.
    - The survival meters (body heat, wetness, food needs) are driven by these values, so shelter and fire matter more or less by season and region.
    - Builds on the survival meters, plant regrowth (and the plant cycles in question 66 of the plant growth work), animals, fire and fuel needs, and the world generation upgrades.
      Seasons last about 28 game days and weather comes with them (decided by Block, 2026-12-17; question 52).
  - **Phase 3, caves and mountains:** caves need light (M5 torches) and belong with M8 mining and cave-ins; true mountains need a taller world.
    Caves started 2026-12-18 (asked for by Block): see `docs/roadmap/world-gen-phase-3.md`.
- **Fully procedural world generation (decided by Block, 2026-12-16; implementation probably begins with the metal ages, M8):** today's map is seeded but laid out by hand in code: one river along a fixed path, three streams from fixed edges, four outcrops at fixed points and one climate.
  The plan is a world built entirely from the seed: river networks found by drainage (water running downhill from springs and joining), lakes and ponds where water collects, biomes from temperature and moisture, mountains, ore bodies and rock types from geology (which M8 prospecting needs: surface signs of copper in the right rock).
  It builds on chunk streaming (phase 2) for a larger or endless map, and makes room for the deferred latitude-based climates.
  Map size and geology answered by Block (2026-12-17, question 36): an endless map with folded and faulted rock layers and ore bodies; built in world generation phase 2.
