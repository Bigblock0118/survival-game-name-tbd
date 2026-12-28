# The northern mixed forest and the taiga (current design)

Part of "Current design" in `CLAUDE.md`. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.
The plan and what is still to come are in `docs/roadmap/taiga.md`; the open choices are questions 4400 to 4409.

- **Where they lie:** `WorldGenerator.mixed_north(x, z, forest)` and `WorldGenerator.taiga(x, z, forest)` give a column's share of each, 0 to 1, from its place on the climate bands (`north_share`, through `WorldGenerator.z_of_latitude`): the mixed forest begins `MIXED_FROM_DEG` (6.2) degrees north of the start, about 10,150 blocks north and just past the temperate band, and the taiga `TAIGA_FROM_DEG` (10), 13,000 blocks north, where the middle band begins; it runs from there to the border (decided by Block, question 4400, 2026-12-26; they were 5 and 15 degrees, about 1,000 and 3,000 blocks north, before the climate bands of `docs/design/world.md`).
  Each edge wandering `NORTH_WANDER_M` (90 m) with the forest noise and blending over `NORTH_EDGE_M` (60 m; Block, question 2508).
  Each edge also swings in slow bays up to 1,200 m further north (`CLIMATE_BAY_M`).
  Both are 0 everywhere in and south of the first 1024 m map (Block, question 2502), which the smoke test checks; the taiga lies inside the mixed forest's share (it is its far end).
  `biome_at` (and `Wind.biome_at`, its cached copy: the two change together) answers `"taiga"` where the taiga's share is over half, off the plains (its hills are taiga too), and `"mixed_forest"` where the mixed forest's share is over half in what would be lowland forest; the Surroundings panel calls them "Taiga" and "Northern mixed forest".
  Static functions of the seed's noise and latitude, so workers call them and playing costs nothing new.
- **Trees:** `GenPlacement._northern` turns a tree cell's species north of z 0, after the bow woods are placed and with hashes of its own (23 to 25), so every tree further south keeps its place, species and size.
  In the mixed forest `MIXED_CONIFER` (30%) of the oaks, elms and yews become spruce, pine or birch (`MIXED_SPLIT`: 40%, 35%, 25%) at its southern edge, rising to `MIXED_CONIFER_N` (75%) at the taiga's (`WorldGenerator.north_frac`, by distance between the two edges); birches stay.
  In the taiga (its share as the chance) the ground picks spruce, pine, birch or larch woods (`Woodlands.TAIGA_MIX`, `docs/design/woodlands.md`; since 2026-12-28, one mix everywhere before): about 34%, 32%, 20% and 13% of its trees.
  Floodplain alders still stand in the carr (`docs/design/floodplain.md`).
- **Larch** (`TreeLogic.SPECIES` `larch`, a softwood conifer): a built tree (`TreeModels._larch`) 13 to 19 m tall, a straight trunk and a narrow, open cone of level branches that sweep up at their ends, carrying small flat tufts of needles on drooping branchlets, with a thin veil over the cone; its crown core is small (0.3), so light shows through it.
  Season look code 11 (`data/climate.json` "season_look" "deciduous", the hornbeam's: gold late in autumn, bare in winter).
  Textures from `tools/trees/larch_textures.py`: reddish scaly bark (the pine's plates, greyer), a card of needle rosettes on a drooping twig, the same tufts packed as its crown texture, a wide red-brown heartwood with a narrow pale sapwood.
  Wood (`data/materials.json`): the hardest and heaviest softwood, decay resistance 75 (it lasts outdoors and in wet ground), heat value 72; tinder and charcoal lines in `data/fire.json`, and it catches fire easier than broadleaves (1.3).
  No baked far view yet (question 4409): it is drawn from its parts at every distance.
- **Ground plants** (`data/plants.json`, models in `tools/plants/taiga_models.py`, merged into `assets/models/voxel_plants.json`; far pictures from `tools/plants/far_sprites.py`):
  - `lingonberry` (where `taiga`): ankle-high evergreen tufts, pale pink bells in months 2 and 3, red berries from month 5 to 8, frost-bronzed in winter; gives `lingonberries`, which keep for 20 days raw.
  - `bilberry` (where `moor_taiga`): the moor's bilberry grows on the taiga's floor too, at `GenPlacement.TAIGA_BILBERRY` (half) of its moor density; on a granite dome it still needs heath.
  - `cloudberry` (where `taiga_wet`, 2.5 to 12 m from water): single stalks with round lobed leaves, a white flower in months 2 and 3, one amber berry in months 4 and 5, dead stalks from month 7; gives `cloudberries` (keep 3 days).
  - `reindeer_lichen` (where `taiga`): pale grey cushions, greyer in winter; gives `reindeer_lichen`, two of which rub into a tinder bundle (`tinder_from_reindeer_lichen`; dryness 80 fresh); it takes 60 days to grow back.
  - Habitats `taiga` and `moor_taiga` grow within 5 m of a tree (the dwarf shrubs and lichens of the forest floor) and away from the water's edge; all three scale with the taiga's share (`GenPlacement._habitat`, reading `WorldGenerator._forest_noise`, set while placing).
  - A plant with `"not_taiga": true` thins out with the taiga's share and is gone in it (`_clump_stands`): wild einkorn and barley, blackberry, elder and ramsons (question 4403).
- **Items:** `lingonberries` and `cloudberries` are berries like the others (eaten, dried on a rack into dried berries, mashed); `reindeer_lichen` is a material.
  Icons and ground models from `tools/items/taiga_art.py` (`assets/models/voxel_items_taiga.json`, `VoxelItems.VOXEL_TAIGA`).
- **No new block:** the taiga's floor is the grass block, thinned under the trees as everywhere (`TallGrass.canopy_at`), with the plants above (question 4402).
- Beavers dam streams in the mixed forest and the taiga too (`BeaverDams`).
- **Animals** (`data/animals.json`; Block, question 2507): a species' `biome` may be a list (`Animals.in_biome`, read by `Animals.habitat_spot`); the elk, lynx and capercaillie have `["mixed_forest", "taiga"]`.
  - `elk`: 150 health, alone or in pairs (`group` 1 to 2), out from 16:00 to 10:00, flees from 30 m; a charger with `charge_m` 0, so it never charges only for coming near, but once wounded it turns on the hunter (26 a gore) until hit twice more or below 55% health (question 4405).
    Its carcass gives `elk_hide` (twice a red deer's weight, material `elk_hide`), 26 meat, 12 bones and 2 antlers; the hide chain copies the red deer's (`scrape_elk`, `dehair_elk`, `brain_tan_bare_elk` to 5 leather, `thong_elk` to 22 cordage).
    Model `AnimalModels._elk`: a shoulder hump and mane, long legs pale below, a long low head with a heavy muzzle and a dewlap, palmate antlers with points along the rim.
  - `lynx`: 22 health, one at a time, out at night, flees from 20 m (question 4406); a pelt chain copied from the fox's (`lynx_pelt` to `lynx_fur`, material `lynx_hide`, warmth 92), the fox's fur garments (a fur cloak takes 2 lynx furs instead of 4 fox furs), the fur-bearers' stock, trade values about twice the fox's.
    Model `AnimalModels._lynx`: a short body high on long legs, big paws, a stub tail with a black tip, a pale cheek ruff and black ear tufts.
  - `capercaillie`: the grouse made twice as big (9 health, `lays` eggs, twice a grouse's meat and feathers), in the small game stock (question 4407); model `AnimalModels._capercaillie` is `_grouse` scaled 1.9 with a green breast, white wing spots, a pale bill and a dark beard.
  - Coats, hide and pelt icons and ground models from `tools/items/taiga_animal_art.py` (recoloured from the red deer, fox and grouse); tracks, beds, stamina and trail wear as their models; sounds borrowed from the red deer, fox and grouse, pitched down.
- F6 Player page, "To the nearest taiga (flying)" (asked for by Kyle, 2026-12-24): `WorldGenerator.nearest_taiga` finds the nearest dry taiga north of the player from the generator's data alone, and `main._jump_far` takes the player there behind the loading screen.
- Field guide: "The northern forests and the taiga" (`data/guide.json` id `taiga`).
