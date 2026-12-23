# The beech and linden wildwood (current design)

Part of "Current design" in `CLAUDE.md`. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.
The plan and what is still to come are in `docs/roadmap/wildwood.md`; the open choices are questions 3110 to 3119.

- **Where it lies:** `WorldGenerator.wildwood(x, z, forest)` gives a column's share of wildwood, 0 to 1, from its latitude: it begins `WILDWOOD_FROM_DEG` (4) degrees south of the start, the edge wandering `WILDWOOD_WANDER_M` (90 m) with the forest noise and blending over `WILDWOOD_EDGE_M` (60 m; Block, question 2508).
  It is 0 everywhere in and north of the first 1024 m map (Block, question 2502), which the smoke test checks.
  `biome_at` (and `Wind.biome_at`, its cached copy: the two change together) answers `"wildwood"` where the share is over half, off the hills and plains; the Surroundings panel calls it "Beech and linden wildwood".
  Static functions of the seed's noise and latitude, so workers call them and playing costs nothing new.
- **Trees:** in `GenPlacement._place_trees`, a tree cell that would grow oak or birch, or a pine or spruce off the hills, becomes wildwood with the share as its chance: 58% beech (15 to 21 m), 32% linden (14 to 19 m), 10% oak.
  The canopy is closed (`WorldGenerator.wild_canopy`: at least `WILDWOOD_CANOPY`, 0.78, off the plains) but only `WILDWOOD_KEEP` (0.55) of the cells keep their tree, since these are bigger trees standing further apart; their trunks are 0.3 to 0.45 m (within question 91).
  Hill conifers, elms by the water and yews stay as they were.
  All of it uses hashes of its own, so every tree north of the wildwood keeps its place, species and size.
- **The two trees** are built trees (`TreeModels._beech`, `_linden`), like elm: species `beech` and `linden` in `TreeLogic.SPECIES` (the lime tree is `linden` in the data so it is not taken for burnt lime, question 3110), with bark, leaf, leaf-card and end-grain textures from `tools/trees/wildwood_textures.py`.
  Beech: a clean smooth grey bole for about half its height with a buttressed foot, limbs leaving steeply and arching out, flat layered sprays, a tall dense dome.
  Linden: a tall trunk with leafy shoots round its foot, limbs arching out and down with upturned ends, a tall dense rounded dome.
  Season look codes 7 and 8 (`data/climate.json` "season_look" "deciduous"; `entity_textured.gdshader` keeps a copy the smoke test checks): beech turns copper and holds its leaves latest, linden turns clear yellow and is bare early.
  They have no baked far view yet, so they are drawn from their parts at every distance like any built species without one.
- **Forest floor:** the `forest_floor` block ("Leaf litter", with `forest_floor_half`), dirt beneath like grass, generated where the wildwood's canopy is closed and breaking into grass in ragged patches toward clearings and the edge (`WorldGenerator._column_data`).
  Tall grass doesn't grow on it, and of the wild plants only woodland ones do (`GenPlacement.FLOOR_WHERES`: forest, under oak, under birch, under beech), so there is little undergrowth.
  It loosens to loose dirt, has its own soil traits (rich and moist: `data/soil.json`), sounds soft underfoot, and is not tilled, worn into trails or grown back yet (question 3117).
  Blocks the generator writes must be among the first 64 states (`BlockRegistry.IDENTITY_MAX`), so it sits after `salt_crust_half` in `data/blocks.json`.
- **Uses:** beech mast (`beech_mast`, where `under_beech`) lies under beeches like acorns under oaks and gives `beech_nuts`, a food eaten raw.
  A linden's bark strips like an elm's (`Gathering.BAST`, `Gathering.strips`) into `linden_bast`, which rets and twists into cord and rope (`linden_bast_cord`, `linden_bast_rope`) of the strongest inner bark (tensile 86 against elm's 78).
  Beech is a hard, hot-burning wood and a good charcoal wood; linden is soft, easy to work and a poor fuel (`data/materials.json`, `data/fire.json`).
- Beaver dams are built in the wildwood's streams as in the lowland forest.
