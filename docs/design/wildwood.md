# The beech and linden wildwood (current design)

Part of "Current design" in `CLAUDE.md`. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.
The plan and what is still to come are in `docs/roadmap/wildwood.md`; the open choices are questions 3300 to 3309 and 3440 to 3449.

- **Where it lies:** `WorldGenerator.wildwood(x, z, forest)` gives a column's share of wildwood, 0 to 1, from its latitude: it begins `WILDWOOD_FROM_DEG` (7.6) degrees south of the start (`WorldGenerator.z_of_latitude`: about 11,200 blocks south, where the middle climate band begins, past the temperate band's edge at 6 degrees; Block, questions 91000, 91005 and 91007), the edge wandering `WILDWOOD_WANDER_M` (90 m) with the forest noise and blending over `WILDWOOD_EDGE_M` (60 m; Block, question 2508).
  Its edge also swings in slow bays up to 1,200 m further south (`CLIMATE_BAY_M`, `docs/design/woodlands.md`).
  It is 0 everywhere in and north of the first 1024 m map (Block, question 2502), which the smoke test checks.
  `biome_at` (and `Wind.biome_at`, its cached copy: the two change together) answers `"wildwood"` where the share is over half, off the hills and plains; the Surroundings panel calls it "Beech and linden wildwood".
  Static functions of the seed's noise and latitude, so workers call them and playing costs nothing new.
- **Trees:** in `GenPlacement._place_trees`, a tree cell that would grow oak or birch, or a pine or spruce off the hills, becomes wildwood with the share as its chance: (shares since the second part: see "The other trees" below; first draft's were) 58% beech (15 to 21 m), 32% linden (14 to 19 m), 10% oak.
  The canopy is closed (`WorldGenerator.wild_canopy`: at least `WILDWOOD_CANOPY`, 0.78, off the plains) but only `WILDWOOD_KEEP` (0.55) of the cells keep their tree, since these are bigger trees standing further apart; their trunks are 0.3 to 0.45 m (within question 91).
  Hill conifers, elms by the water and yews stay as they were.
  All of it uses hashes of its own, so every tree north of the wildwood keeps its place, species and size.
- **The two trees** are built trees (`TreeModels._beech`, `_linden`), like elm: species `beech` and `linden` in `TreeLogic.SPECIES` (the lime tree is `linden` in the data so it is not taken for burnt lime, question 3300), with bark, leaf, leaf-card and end-grain textures from `tools/trees/wildwood_textures.py`.
  Beech: a clean smooth grey bole for about half its height with a buttressed foot, limbs leaving steeply and arching out, flat layered sprays, a tall dense dome.
  Linden: a tall trunk of dark, ridged grey-brown bark with 10 to 16 thin, straight leafy shoots packed round its foot (redone at Kyle's ask, 2026-12-23: they were a leafy ball on a leaning stalk), limbs arching out and down with upturned ends, a tall dense rounded dome.
  Season look codes 7 and 8 (`data/climate.json` "season_look" "deciduous"; `entity_textured.gdshader` keeps a copy the smoke test checks): beech turns copper and holds its leaves latest, linden turns clear yellow and is bare early.
  Each has three baked far views (`data/far_art.json`), imported compressed with mipmaps like every far tree picture (the smoke test checks it; five species first went in uncompressed, fixed 2026-12-24).
- **Forest floor:** the `forest_floor` block ("Leaf litter", with `forest_floor_half`), dirt beneath like grass, generated where the wildwood's canopy is closed and breaking into grass in ragged patches toward clearings and the edge (`WorldGenerator._column_data`).
  It is drawn as dirt with a thin scatter of single fallen leaves lying on it, the earth showing between them, and its sides are plain dirt with a leaf hanging over the edge here and there (asked for by Kyle, 2026-12-23: "a thin layer of leafs ontop of the dirt"; `tools/ground/wildwood_ground.py`).
  Tall grass doesn't grow on it, and of the wild plants only woodland ones do (`GenPlacement.FLOOR_WHERES`: forest, under oak, under birch, under beech), so there is little undergrowth.
  In spring, wild leek (`ramps`) grows across the wildwood's leaf litter in wide, ragged carpets (`GenPlacement._place_wildwood_ramps`: 2 m grid inside 32 m patches, modest per-chunk counts) and dies back from mid summer through winter (`hidden_months` `[4, 11]` in `data/plants.json`, for the carpet stands only, marked `spring_only`; the valley's own leeks stay all year; Block, question 3304 (a)).
  It loosens to loose dirt, has its own soil traits (rich and moist: `data/soil.json`), sounds soft underfoot, and is not tilled.
  It wears into trails like grass (Block, question 3307 (a), 2026-12-24; `Trails.wears`): enough walking turns it to trail earth, with no trodden stage of its own, and game trails laid through the wildwood show as trail earth too.
  Bare ground under the wildwood (dirt dug open, or an unused trail's earth) takes litter back, not grass: where the generator laid the litter floor, or within `spread.litter` `radius_m` (6 m) of a beech or linden, `PlantSpread.creep_grass` lays `forest_floor` again only in autumn (`seasons`), with `per_day` (0.5) chance a game day, and keeps the column watched through the rest of the year (`PlantSpread.litter_ground`, `litter_falls`; `data/plants.json` "spread").
  It sits after `salt_crust_half` in `data/blocks.json`, since blocks the generator wrote had to be among the first 64 states then; since 2026-12-27 the generator writes any state (`docs/design/block-states.md`).
- **Uses:** beech mast (`beech_mast`, where `under_beech`) lies under beeches like acorns under oaks and gives `beech_nuts`, a food eaten raw.
  Three nuts also make one pressing of lamp oil (Block, question 3305).
  A linden's bark strips like an elm's (`Gathering.BAST`, `Gathering.strips`) into `linden_bast`, which rets and twists into cord and rope (`linden_bast_cord`, `linden_bast_rope`) of the strongest inner bark (tensile 86 against elm's 78).
  Beech is a hard, hot-burning wood and a good charcoal wood; linden is soft, easy to work and a poor fuel (`data/materials.json`, `data/fire.json`).
- Beaver dams are built in the wildwood's streams as in the lowland forest.
- Where a floodplain (`docs/design/floodplain.md`) runs through the wildwood it keeps its own trees and ground: `GenPlacement._place_trees` sets the wildwood share to 0 on it, and no leaf litter is laid where the flood share is over 0.6.
- **The other trees (asked for by Kyle, 2026-12-23; shares open, question 3440):** of the wildwood's own trees 70% are beech and linden, one leading where the ground is dry and the other where it is damp (since 2026-12-28, `docs/design/woodlands.md`; 46% and 24% everywhere before), 10% hornbeam (9 to 14 m), 8% ash (16 to 22 m), 6% maple (12 to 17 m) and 6% oak (hash 20 picks).
  Ash, maple, hornbeam, crab apple and wild cherry are built trees too, all shaped by one function, `TreeModels._broadleaf`, from a row of numbers each in `TreeModels.BROADLEAF` (where the limbs start, crown width, limb count, lean, reach and droop, leaf clump size and flatness).
  Season look codes 9 to 13: ash drops its leaves first, still half green; maple turns orange; hornbeam yellow and latest of these; crab apple yellow; wild cherry red.
  Each has its wood in `data/materials.json` and its lines in `data/fire.json`: ash is tough and springy, hornbeam the hardest wood and the hottest fuel.
  Their textures are drawn by `tools/trees/wildwood_textures2.py`.
- **Fruit trees:** where the wildwood's share is over 0.02 and it thins out (share under `WILDWOOD_EDGE`, 0.85, or the lowland wood's own canopy under `WILDWOOD_GLADE`, 0.4: a glade's rim), `WILDWOOD_FRUIT` (0.3) of the tree cells grow a crab apple (5 to 8 m) or a wild cherry (10 to 15 m), half each, with slight trunks; none stand in the deep wood.
  Fallen fruit are wild plants under them (`crab_apple_fall` where `under_crab_apple`, `cherry_fall` where `under_wild_cherry`, each with its own `place_salt` so no other plant moves), hidden out of season with `hidden_stage` as mushrooms are: cherries in months 3 and 4, crab apples in months 6 to 8.
  They give `crab_apples` (keep for weeks) and `wild_cherries` (a day or two), eaten raw, dried, stewed or pressed (Block, question 3441 (b); see `docs/design/juicing.md`).
- **Aurochs (asked for by Kyle, 2026-12-23):** species `aurochs` in `data/animals.json` with `"biome": "wildwood"`: `Animals.habitat_spot` gives no spot for a species outside its biome (`Wind.biome_at`), so it spawns only in the wildwood (Block, question 2507).
  Herds of 2 to 4, by day, in the trees; it charges like the boar (`charge`), harder (question 3442).
  Its carcass (`carcass.aurochs`) gives `aurochs_hide`, which is scraped, dehaired, dried to `aurochs_rawhide` or brain-tanned like a red deer's, in bigger amounts; its stock is `wild_cattle` (`WildStocks`).
  The model is `AnimalModels._aurochs`; its coat and hide pictures are recoloured from the wolf's coat and the red deer's hides (`tools/items/aurochs_art.py`), and its sounds are the boar's and the stag's pitched down (question 3444).

