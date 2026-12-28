# More biomes: brainstorm (asked for by Block, 2026-12-23)

Part of the plan in `ROADMAP.md`.
Block asked to brainstorm more biomes while Kyle works on rivers running to the sea (2026-12-23).
Nothing here is built.
Every biome below is a proposal; the choices are questions 2500 to 2509 (`docs/questions/q2500-biomes.md`) and 2510 to 2519 for the moor, its peat and tin smelting (`docs/questions/q2510-granite-moor.md`).
Build only what Block or Kyle selects, after the questions it needs are answered.

## Decided

- **Kyle builds the biomes, alongside his rivers to the sea** (decided by Block, 2026-12-23: "kyle is building these for now not us"); Block asked for this plan to be on GitHub as soon as possible so Kyle can work from it.
  Claude sessions don't build biomes unless Block or Kyle asks.
- **Block approved six more blocks and terrain features to start now (2026-12-27: "these are good additions we can start on now as well"), from the missing blocks research against Vintage Story and TerraFirmaCraft.**
  Three of them belong to this plan: chalk with flint bands (the chalk cliffs under "Shores along Kyle's coast"), mud, mudflats and a topsoil over subsoil layer (salt marsh and estuary), and bog iron under the fen (question 3105).
  On 2026-12-27 Kyle had no open pull request or branch on any of them.
  Block then asked for them to be built now by Claude sessions (2026-12-27: "we are building them now kyle is waiting on a credit reset to go back to working on this project"), so the rule above that Claude sessions don't build biomes is lifted for these three.
  Chalk with flint bands and mud with topsoil layers each have their own thread and pull request.
  Mud with topsoil layers: first draft on main (pull request 988), plan in `docs/roadmap/mud-and-topsoil.md`: the `mud` ground exists for still-water beds, low shores and estuary flats, so Kyle's salt marsh and estuary shores can use it, and the sea's sand shallows stay sand away from river mouths.
  Bog iron is its own pull request after the hematite and limonite ore (pull request 982), and question 3105 stays open until Block or Kyle answers it.
  The other three are built by Claude sessions in their own pull requests, as they sit outside the biomes: hematite and limonite ore with a slate rock band (pull request 982), hot springs and steaming ground in the volcanic fields (pull request 983), and boulders with surface marker stones.
- **The granite moor with tin in the streams is designed first** (decided by Block, 2026-12-23, question 2500 (a)); its design draft is below.
- **Layout: climate biomes by latitude and wetness, local biomes by ground and water** (decided by Block, 2026-12-23, question 2501 (a)), as described under "How biomes could be laid out".
- **The moor's ground is a granite dome, a region feature like the volcanic fields** (decided by Block, 2026-12-23, question 2510 (a)).
- **Tin comes from the moor's streams first** (decided by Block, 2026-12-23, question 2511 (a)): its grains are found by panning and the sluice below the dome, and digging the veins in the granite comes with deeper mining later.
- **Tin moors are rare: one or two within the 8 km each way, none in the first map** (decided by Block, 2026-12-23, question 2506 (a)).
  The nearby tin moors stay 2 to 7 km from the start. Others occur rarely out to the border (Block, question 91004 (b), first draft on main (pull request 996)). See question 99601 for spacing.
- **Tin smelting is built with the moor, so bronze can start right after** (decided by Block, 2026-12-23, question 2512 (b)); its draft is below.
- **All five moor plants come in the first draft:** heather, bilberry, gorse, bracken and cotton grass (decided by Block, 2026-12-23, question 2513 (a)).
- **The moor has blanket peat in its wettest hollows, built with the moor** (decided by Block, 2026-12-23, question 2514 (b)); the fen and bog biome would have peat too.
- **Tin metal is only for bronze:** tin is kept for alloying, with no tin objects of their own (decided by Block, 2026-12-23, question 2516 (a)).
- **Tin stone smelts only in the shaft furnace** (decided by Block, 2026-12-23, question 2515 (b)), so tin needs the bigger furnace built first.
- **Cut peat dries in a peat stack on the ground**, over a few game days and slower in rain, like a woodpile (decided by Block, 2026-12-23, question 2517 (a)).
- **The first 1024 m map keeps the biomes it has** (lowland forest, open plains, conifer hills); new biomes appear only beyond it (decided by Block, 2026-12-23, question 2502 (a)).

## What the world has now (main, 2026-12-23)

- Three biome layers, from noise and the same at every latitude: lowland forest (oak and birch), open plains (meadow, tall grass) and conifer hills (pine, spruce, thin soil, bare rock), named by `WorldGenerator.biome_at` (cached for hot paths as `Wind.biome_at`).
- Local features on top of them: drainage basins with lakes, rivers, streams, fords and waterfalls (`Basins`), marsh rings round ponds (reeds, rushes, sphagnum, cattails), limestone outcrops, karst caves, fissures and rock shelters, volcanic fields of basalt and obsidian (one region in three), salt springs on faults, beaver dams.
- Rock from `Geology`: granite under beds of sandstone, shale and limestone with chert, one fault a region, copper ore along faults.
- Soil traits per column (`Soil.traits`: hardness, nutrients, moisture, drainage) from five grounds: grass, dirt, clay, sand, gravel.
- Latitude comes in three bands each way from the start (Block, 2026-12-26, questions 91000, 91005 and 91006; first draft on pull request 910): rising evenly from 0 to 6 degrees across the first 10,000 blocks (question 91007: midwinter about 5 °C colder at the temperate band's north edge, 5 °C warmer at its south edge), 10 degrees for the next 30,000 and 25 degrees to the border, each change spread over the first 3,000 blocks of the band entered (`WorldGenerator.latitude_deg`, and `z_of_latitude` for where a latitude begins).
  Before that it ran 5 degrees a km and held at 25 degrees past 5 km.
  The air loses 0.6 °C of yearly mean a degree north and the yearly swing grows by 0.25 °C a degree (`data/climate.json` "temperature"), and the south is drier (`lat_wet`).
  So the far north (25 degrees) has a yearly mean near -5 °C, summers near 11 °C and winters near -21 °C, and the far south a mean near 25 °C with little winter.
- The trees and plants don't follow latitude yet: the far north still grows the start's oak forest at a mean of -5 °C, which is the biggest realism gap.
- Trees: oak, birch, pine, spruce, elm, yew (plus willow, hazel and elder as plants).
  Animals: hare, grouse, trout, pike, perch, eel, duck, goose, beaver, badger, bear, red and roe deer, boar, fox, wild goat and sheep, wolf.
  Already decided to come later: lynx, elk and aurochs (Block, 2026-12-16), and lime (linden) trees in a tree pass (Block, question 1561).
- Progression gaps a biome could fill: bronze needs tin and the iron age needs iron ore, and the world has neither yet (`docs/roadmap/later-ages.md`).

## Kyle's rivers to the sea

Kyle's work on rivers reaching an ocean was not on GitHub when this was written (no branch or pull request at 02:50 UTC, 2026-12-23).
So the coastal ideas below are written as hooks on whatever his sea becomes, not as a layout.
What a shore biome would need from his work: a sea level, a distance to the sea per column (like `VoxelWorld.wdist`), whether sea water is a liquid kind of its own (salty, like brine), and whether there are tides.
Shore biomes should be planned with Kyle once his branch is up, and built after it merges.

## How biomes are laid out (decided by Block, question 2501 (a))

Two kinds of biome, chosen by different things.

- **Climate biomes** follow the latitude's temperature and how wet the place is (the same numbers the weather already uses), so walking north goes from today's forest into mixed forest, taiga and tundra, and walking south into broadleaf wildwood, then scrub or steppe where it is dry.
- **Local biomes** follow the ground and water inside any climate: fens and bogs on basin floors and lake margins, moor on high granite, floodplain along big rivers, shore types along Kyle's coast.
- Edges blend over a band of tens of metres with noise (an ecotone), so trees thin out and mix rather than stopping at a line (decided by Block, 2026-12-23, question 2508 (a)).
- New animals come with the biome they live in and are built with it, not in a separate animal pass first (decided by Block, 2026-12-23, question 2507 (a)).
- Cost: `biome_at` stays a static function of the seed, noise and latitude that workers can call, read once per column at generation, so playing costs nothing new.
  Changing generation bumps `SaveSystem.VERSION` and rewrites `tests/golden/generation.txt`.

## Ranked proposals

Ranked by how much each one adds for what it costs: whether it fills a progression gap, how many existing systems it ties together (the feature expansion test, `docs/roadmap/feature-expansion.md`), how much new art it needs, and whether it waits on other work.

### 1. Granite moor and heath, with tin in the streams

- **Looks:** open rolling upland of heather, bilberry, gorse and bracken, granite tors (stacks of weathered boulders) on the tops, thin acid soil, blanket peat in the wettest hollows, a few wind-bent rowan and birch in sheltered gullies.
- **Climate:** cool and wet at any temperate latitude; windy and often misty (the hills already get more rain and wind, `hill_wet`, `Wind.local_mult`).
- **Where:** where `Geology` brings granite up near the surface on high ground; rare.
- **Plants:** heather (bedding, thatch, brooms, a yellow dye), bilberry (food and a blue dye), gorse (a fast, hot fuel for ovens and kilns), bracken (bedding, and its ash for potash later), cotton grass in wet spots.
- **Animals:** grouse, hill goats and sheep already live on hill ground; ravens and adders could come later.
- **Resources:** tin stone (cassiterite) washed into the stream gravels, found by panning and the sluice as tin was on Dartmoor and in Cornwall from the Bronze Age; granite slabs from the tors for querns and paving.
- **Hazards:** exposure (wind chill on open ground, little shelter), fog, and few trees, so fuel has to be gorse, heather or peat.
- **Ties into:** panning and sluices, crushing and washing ore, the bronze stage, wind, soil traits, grazing and herding, fire fuel, dyes.
- **Art and data:** heather, gorse, bilberry, bracken and cotton grass plants (models and icons), a heath ground texture, tin stone and its ore items, tor boulders from the existing granite, a field guide page.
  Tin smelting and bronze themselves are the later-ages work, not this biome.

### 2. Fen and bog

- **Looks:** flat, wet ground round lakes and on basin floors: sedge fen with reeds and willow and alder carr at the edges, raised bog further in with a sphagnum carpet, dark pools, cotton grass, cranberries and dead pine snags.
- **Climate:** any cool or temperate latitude, more common going north; always wet underfoot; frozen hard in winter.
- **Where:** low, flat ground near lakes and slow rivers (the basins' lakes give the places).
- **Plants:** sphagnum (already in the game), cotton grass, cranberry (cloudberry further north), bog myrtle (an insect repellent, and a flavouring for mead), bogbean, reeds and rushes.
- **Animals:** ducks, geese and beavers already; cranes, otters, frogs and elk could come later.
- **Resources:** peat, cut with a spade and dried in stacks into a slow fuel that also smokes food; bog iron ore (limonite) under the fen where iron-rich water seeps, the ore Iron Age Scandinavia smelted; bog oak (blackened old trunks).
- **Hazards:** soft ground that slows and tires you and refuses buildings, crossed on a trackway of hurdles or planks, with no sinking (decided by Block, 2026-12-23, question 2504 (a)), cold wet feet, unsafe standing water, biting flies in summer, easy to lose your way on flat ground.
- **Ties into:** spade digging, drying and curing (peat stacks), fire fuel and smoking, the iron age bloomery, unsafe water and food poisoning, wetness, snow and ice (winter crossings), hurdles and planks laid as trackways (like the Sweet Track, about 3800 BC), soil traits (wet, acid, poor).
- **Art and data:** peat and peat half blocks, cut peat and bog iron items, cotton grass, cranberry and bog myrtle plants, a darker bog water tint, a field guide page.

### 3. Shores along Kyle's coast

Chosen by what the coast is made of, once Kyle's sea exists (see above).

- **Sand dunes and beach:** marram grass, sea buckthorn (a sour winter berry), driftwood, beach flint and amber.
- **Salt marsh and estuary:** where a river meets the sea; samphire and sea beet, cockles and oysters, mudflats, and sea water boiled for salt in clay pans the way coastal salt was made in later prehistory (the salt system's brine boiling already works).
- **Chalk or limestone cliffs:** bands of fresh flint in the cliff face, seabird eggs on ledges reached with rope ladders, caves at the foot.
- **Rocky shore:** limpets, mussels and seaweed (a fertiliser for plots and compost), seals hauled out on the rocks (fat and hides).
- **Hazards:** storms off the sea, cold water, raw shellfish (the food poisoning system already handles it), tides if Kyle adds them (question 2505).
- **Ties into:** salt, knapping, rope ladders, food poisoning, farming and compost, hide work, fishing, the trade planned in `docs/roadmap/settlements-and-trade.md` ("salt from the coast").
- **Art and data:** sand and shingle looks, marram, samphire and sea buckthorn plants, shellfish and seaweed items, a seal, a field guide page; the sea's own water look is Kyle's work.
- Shell middens (heaps of eaten shells, as at Ertebølle sites in Denmark) could also be a find like the abandoned camps.

### 4. Northern forests by latitude: mixed forest, then taiga

- **First draft on main (pull request 935, which carried Kyle's pull request 743 in his trees pack; Kyle, 2026-12-24):** planned in `docs/roadmap/taiga.md` with questions 4400 to 4409: the mixed forest and taiga by latitude, the larch, lingonberry, cloudberry, reindeer lichen and bilberry on the taiga's floor; elk, lynx and capercaillie come next.

- **Looks:** north of the start, oak gives way to birch, pine and spruce (a mixed forest belt from about 10,000 blocks north), then dark spruce and pine taiga with birch and larch, lichen on the ground and deep winter snow (from 13,000 blocks north to the border; Block, question 4400, 2026-12-26).
- **Climate:** already there in the numbers: cool to very cold winters, short winter days, long summer days (`Calendar.daylight`).
- **Plants:** lingonberry, bilberry, cloudberry in wet hollows, reindeer lichen, birch bark everywhere.
- **Animals:** elk and lynx (already decided to come), capercaillie, more wolves and bears; fewer boar and roe deer.
- **Resources:** birch bark and resin in plenty, pitch, fur animals at their best.
- **Hazards:** deep cold, deep snow, long nights.
- **Ties into:** snow and ice, sledges on snow, fur and clothing warmth, resin glue and pitch, wild stocks, the existing tree species.
- **Art and data:** mostly data (tree mix by latitude in `GenPlacement`, plants' `where`), a larch tree model, two or three berry plants, a lichen ground look, elk and lynx models when those animals are built.
  Cheapest of the list, and it fixes the oak forest in a -5 °C north.

### 5. Southern broadleaf wildwood: beech and lime

- **First draft on main (pull request 554; Kyle, 2026-12-23):** planned in `docs/roadmap/wildwood.md` with questions 3300 to 3309 and 3440 to 3449; it now has ash, maple, hornbeam, crab apple, wild cherry and the aurochs too (asked for by Kyle, 2026-12-23).
- **Looks:** south of the start, tall shady beech and lime woods with ash, maple and hornbeam, little undergrowth under the closed canopy, mushrooms in autumn.
- **Climate:** mild winters, warm summers.
- **Plants:** beech mast (food for boar and pigs, and an oil), hazelnuts, wild garlic in spring, wild cherry and crab apple at the edges.
- **Animals:** aurochs (already decided to come), boar and red deer in numbers, wild cat.
- **Resources:** lime bast for the strongest inner-bark cord, beech for fuel and charcoal, lime honey.
- **Ties into:** cordage, husbandry (pannage, aurochs tamed later), bees, charcoal, the planned lime trees (question 1561).
- **Art and data:** beech, lime, ash and maple tree models with far views (the largest cost here), mast and nut items, an aurochs model.

### 6. Floodplain and alder carr along big rivers

- **Looks:** wide flat valley floors along the larger rivers, with old cut-off loops (oxbow ponds), alder and willow carr, reed beds, flood meadows.
- **Plants:** alder (a wood that lasts under water, for piles and trackways), meadowsweet, reeds for thatch.
- **Resources:** deep alluvial silt (the best farming soil), clay banks for pottery, eels and pike.
- **Hazards:** wet ground, mosquitoes; spring floods only if water levels ever change with the seasons (today only the current does, Block, question 166).
- **Ties into:** farming and soil nutrients, pottery clay, thatch, fishing, weirs, beaver dams, mills on a strong current.
- **Art and data:** an alder tree, meadowsweet, a silt ground look; most of the rest exists.
- **Status:** started by Kyle (2026-12-23); first draft on main (pull request 582), tried by Kyle on his graphics card: the plain, oxbow ponds, deep silt, alder carr and meadowsweet.
  Plan and what is left: `docs/roadmap/floodplain.md`; questions 3430 to 3438 (`docs/questions/q3430-floodplain.md`).

### 7. Dry steppe with gallery forest

- **Looks:** rolling dry grassland in the drier south and inland, trees only along rivers (gallery forest), scattered shrubs.
- **Climate:** hot dry summers, cold winters, little rain.
- **Plants:** feather grass, wild grains in natural stands (einkorn and barley, already in the game and decided to be domesticated, question 2215), wild onion, sage.
- **Animals:** wild horse, aurochs or bison, great bustard, saiga.
- **Hazards:** grass fires spreading in the wind (fire spread already burns grass), thirst far from rivers, summer heat (body heat runs hot too: decided by Block, 2026-12-23, question 2503 (a), and in any hot summer weather, question 3630 (c); first draft on main, pull request 652, `docs/design/summer-heat.md`).
- **Ties into:** tall grass, fire spread, wind, farming and seed keeping, drive fences and herding, water containers.
- **Art and data:** steppe grass looks, a horse and bison model, a few plants.

### 8. Tundra in the far north

- **Looks:** treeless rolling ground beyond the taiga: dwarf birch and willow, moss, lichen, frost-heaved ground, snow most of the year.
- **Animals:** reindeer herds (antler, hides, meat), arctic fox, ptarmigan, musk ox.
- **Resources:** almost no wood: fuel is bone, fat and dwarf shrubs, as on the ice-age steppe; antler shed by reindeer.
- **Hazards:** extreme cold, whiteouts, frozen ground hard to dig (permafrost).
- **Ties into:** fat lamps, bone and antler working, herds, snow, fur clothing.
- **Art and data:** tundra ground looks, dwarf shrubs, reindeer and arctic fox models; a bone fire is a new fuel.

### 9. Warm-south scrub (maquis)

- **Looks:** evergreen oak and juniper scrub on limestone, wild olive, fig and grapevine, aromatic herbs.
- **Climate:** dry hot summers, mild wet winters.
- **Resources:** olives for oil in the press, wild grapes for juice and wine (juicing and fermenting already work), herbs.
- **Hazards:** summer fires, little water, heat (body heat runs hot: question 2503 (a)).
- **Ties into:** the press, juicing and fermenting, limestone, lime burning, caves.
- **Art and data:** holm oak, olive and juniper models (large cost), grapevine and herb plants.

### 10. Semi-desert and salt flats in the dry far south

- **Looks:** sparse shrubs and bare ground, dry closed lakes turned to salt flats (the basins already end in closed lakes).
- **Resources:** salt, gypsum for plaster, flint in desert pavement.
- **Hazards:** heat and thirst above all (body heat running hot is a first draft on main, pull request 652; desert heat hazard waits on the desert biome, question 2503 (a)).
- **Ties into:** salt, drainage basins, water carriers, plaster and lime.
- **Art and data:** dry ground looks, shrubs, a dry lake surface; needs heat first.

### Waiting on other work

- **Mountains and alpine meadows** needed a taller world, which Block placed later (question 34).
  Block asked for a 320-block-tall world on 2026-12-23 and chose mountain ranges with peaks near 200 m (question 3220); the plan is in `world-height-and-mountains.md`.
- **Karst plateau** (sinkholes, streams that vanish underground) is mostly built already as limestone outcrops and caves; sinkholes could be a small addition.

### Small features that could come with any biome

- Hot springs in the volcanic fields: warm water to warm up in during winter, sulphur.
  Block picked this on 2026-12-27; the plan is in `docs/roadmap/hot-springs.md`.
- Sinkholes on limestone ground that open into the caves below.
- Shell middens on shores and old trackways in bogs as finds, placed like the decayed camps.

## Granite moor: design draft (partly built)

A first sketch for Block to shape through questions 2510 to 2519; nothing here is decided beyond question 2500.
Partly built, first draft on main (pull request 535, Kyle, 2026-12-23); its design is in `docs/design/granite-moor.md`.
Built: the granite dome in world generation (one or two nearby, rare further out, none in the first map), the rolling upland of heath on thin soil, tors and boulders, peat hollows, the five plants with models for every season, and the ragged edge (question 2508).
Also built: what the plants give (heather, bilberries, gorse, bracken, cotton grass) with icons and ground models, gorse and heather as fuel, heather and bracken beds, peat cut into turves that dry in a peat stack and burn slow and low (question 2517 (a)), and a field guide page.
Kyle approved the look from previews on 2026-12-23 ("looks right"); the previews in `docs/previews/moor/` wait for Block's view.
Stream tin is built too: streams that cross a dome carry black tin sand, found by pan and sluice and washed in the pan to tin stone (question 2511 (a)).
Tin smelting in the shaft furnace is a first draft on main too (pull request 574; see "Tin smelting" below).
Not built yet: heather thatch, the heather and bilberry dyes, peat smoke for the smokehouse and a field guide picture are left for later.
Questions from building it, 3330 to 3335, were answered by Kyle on 2026-12-23 (`docs/questions/q3330-granite-moor-build.md`): heather at about a tenth of the ground, firm peat, birch and rowan later, the moor as open hill ground (built), a stream of its own for each dome (built), cotton grass as tinder.

- **The ground (decided by Block, question 2510 (a)):** a granite dome is a region feature like a volcanic field: `Geology` pushes granite up through the beds in a broad, ragged round area a few hundred metres across, and `WorldGenerator._column_data` raises the land over it into a rolling upland some 10 to 15 m above the land round it.
  Soil there is thin and sandy (one block, low nutrients, well drained), tors of bare granite blocks stand on the highest points, and boulders lie scattered on the slopes.
  None in the first map (question 2502), and one or two nearby (question 2506 (a)), with rare further moors on the larger map (91004).
- **Water:** the dome's slopes are high ground, so the drainage basins' streams start on it and run off it; the streams' beds there are gravel and coarse sand.
- **Tin (decided by Block, question 2511 (a): stream tin now, veins later):** tin stone (cassiterite) lies in thin veins in the dome's granite near its edges; the streams wear it out and carry the heavy black grains down into their gravel.
  `Panning.richness` already follows a stream upstream and counts copper ore under the ground; it would count tin veins the same way, so a pan shows "heavy black grains" below a tin-bearing dome.
  The sluice washes more gravel at once, as for copper.
  Digging the veins themselves waits for deeper mining.
  Tin stone is smelted to tin metal from the first draft (question 2512 (b)); see "Tin smelting: design draft".
- **Plants (decided by Block, question 2513 (a): all five):** heather (bedding, thatch, a yellow dye), bilberry (a summer fruit and a blue dye), gorse (a hot, fast fuel), bracken (bedding) and cotton grass in the wet hollows, with few trees: wind-bent birch and rowan in the gullies only.
  Tall grass gives way to heather, so the moor reads differently from the plains at a distance.
- **Peat (decided by Block, question 2514 (b)):** blanket peat a block or two deep lies in the moor's wettest hollows, under cotton grass and sphagnum.
  It is cut with the spade into turves of wet peat, stacked on the ground in a peat stack to dry like a woodpile (question 2517 (a)) and burnt as a slow, low, smoky fuel that suits a hearth and the smokehouse more than a smelting fire.
  It needs peat and peat half blocks, wet and dry peat items, and a fuel entry in `data/fire.json`.
- **Animals:** the hill game already living on hill ground (wild goats and sheep, grouse); nothing new needed for a first draft.
- **What makes it hard:** open to the wind (the local wind already rises on high ground), cold and wet, mist, and little wood, so fuel is gorse, heather, dried peat or what you carry up.
- **Art and data:** a heath ground look, heather, gorse, bilberry, bracken and cotton grass plant models and icons, tin stone grains and their item, tor boulders from the existing granite, a field guide page; previews go to Block before they go in.
- **Cost:** generation reads the dome once per column on the workers (like `Geology.vent_of`), so playing costs nothing new; it changes generation, so it bumps `SaveSystem.VERSION` and rewrites the generation golden file.

## Tin smelting: design draft

Built: first draft on main (pull request 574, built on the moor's pull request 535 for its `tin_stone` item; asked for by Kyle, 2026-12-23).
Built: tin stone smelting in the shaft furnace alone, tin ingots (`tin_cake`), one metal per shaft, the crucible refusing tin, the guide's smelting page and smoke checks (`tests/smoke_tin_smelting.gd`).
Next step: Block's look at the tin ingot icon and ground model.

Block chose to build tin smelting with the moor (question 2512 (b)), so the bronze stage can start right after; alloying copper and tin into bronze stays the later-ages work (`docs/roadmap/later-ages.md`).

- **Washing:** tin grains from the pan or sluice come out mixed with sand; like crushed copper ore, they are washed before smelting.
- **Smelting (decided by Block, question 2515 (b): shaft furnace only):** washed tin stone is a charge item for the shaft furnace alone (`ShaftFurnace`), which already needs the bellows through its tuyere to reach smelting heat.
  The crucible and the open bowl furnace refuse it, with a line saying it needs the shaft furnace's heat.
  A shaft holds one metal at a time, so it smelts copper or tin, not both, until bronze.
- **Casting:** tin comes out in the same 0.5 kg lots as copper and, as the shaft furnace does now, is broken out cool as tin cakes (the copper cake's twin), kept for bronze.
- **Use (decided by Block, question 2516 (a)):** tin cakes wait for bronze; nothing is cast from tin alone.
- **Branches:** the moor (world generation) and tin smelting (metal) are two systems, so they go on two branches, the moor first; smelting needs the tin stone item the moor branch adds.
- **Art and data:** washed tin stone and tin cake icons and ground models, a field guide section on the smelting page; numbers in `data/metal.json`.

## Next step

Every question the moor and tin smelting need is answered (2500 to 2502, 2506, 2510 to 2517).
Kyle builds them (Block, 2026-12-23), alongside his rivers to the sea.
Suggested order for whoever builds: art previews of the moor plants, heath ground, peat and tin stone for Block (field guide pictures and new art are shown to Block first, `CLAUDE.md`), then a world generation branch for the granite moor (dome, tors, soil, plants, peat, stream tin), then a metal branch for tin smelting in the shaft furnace.
Still open for later biomes: questions 2503, 2504, 2507 and 2508; the shore types are Kyle's to plan with his sea.
Question 2505 was answered by Kyle (2026-12-23): tides, the sea one surface rising and falling with the moon's cycle; first draft on main (pull request 519, `docs/roadmap/ocean-and-coasts.md`).
The hooks a shore biome needs are on main (pull request 519): `Basins.SEA_LEVEL`, the distance to the shore (`Sea.shore_dist`, `Basins.sea_dist`), and sea water drawn as weak brine (`Salt.strength_at`).
