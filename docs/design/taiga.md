# The northern mixed forest and the taiga (current design)

Part of "Current design" in `CLAUDE.md`. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.
The plan and what is still to come are in `docs/roadmap/taiga.md`; the open choices are questions 4400 to 4409.

- **Where they lie:** `WorldGenerator.mixed_north(x, z, forest)` and `WorldGenerator.taiga(x, z, forest)` give a column's share of each, 0 to 1, from its latitude (`north_share`): the mixed forest begins `MIXED_FROM_DEG` (5) degrees north of the start and the taiga `TAIGA_FROM_DEG` (15), each edge wandering `NORTH_WANDER_M` (90 m) with the forest noise and blending over `NORTH_EDGE_M` (60 m; Block, question 2508).
  Both are 0 everywhere in and south of the first 1024 m map (Block, question 2502), which the smoke test checks; the taiga lies inside the mixed forest's share (it is its far end).
  `biome_at` (and `Wind.biome_at`, its cached copy: the two change together) answers `"taiga"` where the taiga's share is over half, off the plains (its hills are taiga too), and `"mixed_forest"` where the mixed forest's share is over half in what would be lowland forest; the Surroundings panel calls them "Taiga" and "Northern mixed forest".
  Static functions of the seed's noise and latitude, so workers call them and playing costs nothing new.
- **Trees:** `GenPlacement._northern` turns a tree cell's species north of z 0, after the bow woods are placed and with hashes of its own (23 to 25), so every tree further south keeps its place, species and size.
  In the mixed forest `MIXED_CONIFER` (30%) of the oaks, elms and yews become spruce, pine or birch (`MIXED_SPLIT`: 40%, 35%, 25%) at its southern edge, rising to `MIXED_CONIFER_N` (75%) at the taiga's (`WorldGenerator.north_frac`); birches stay.
  In the taiga (its share as the chance) every oak, birch, elm or yew cell is re-picked as spruce, pine, birch or larch (`TAIGA_SPLIT`: 45%, 27%, 16%, 12%), and the pines and spruces of higher ground are larch (`TAIGA_HILL_LARCH`, 15%) or birch (`TAIGA_HILL_BIRCH`, 12%) now and then.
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
- Field guide: "The northern forests and the taiga" (`data/guide.json` id `taiga`).
