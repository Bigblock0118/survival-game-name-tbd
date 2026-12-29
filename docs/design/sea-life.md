# Sea life (current design)

Asked for by Kyle (2026-12-23): fish for the sea, crabs and lobsters, edible seaweed, plants that aren't food, and fish that school in real life swimming in schools.
Kyle chose the recommended list ("all recommended", 2026-12-23); mackerel, an optional extra, was left out.
This is how it works now, a first draft built on the sea (`docs/design/sea.md`).
When a branch changes this system, it updates this file in the same pull request.
The fishing banks, boulder reefs and lagoons, and what crowds there, are in `docs/design/sea-places.md`.

## Fish and shellfish

- F6, Player page, Sea row: "A crab near me (in the sea)" puts an edible crab on the sea bed within 60 m of the player where one could live (`Animals.debug_spawn_near`, `debug_spawn_crab`; Kyle, 2026-12-28, testing crabs).
- Five sea species in `data/animals.json`: cod, herring, flounder, edible crab and lobster, all habitat `water`.
- `waters` says which water a fish lives in: `fresh` (lakes, rivers, streams; the default), `sea` (out at sea, `Sea.at`) or `both` (the eel).
  `Animals.in_waters` checks it for spawning (`Animals.habitat_spot`) and for trap catches (`Traps.lives_here`), so trout, pike and perch no longer spawn or bite in the sea, and the sea kinds only there.
- `bottom` species (flounder, crabs, lobster) rest a hand above the bed (`Animals.bed_spot`) and follow it up and down as they move (`Animals._step_spot`), instead of keeping one depth.
- `spawn_chance` is the share of spawn attempts that go ahead: the edible crab 0.9 (up to 4 near a player, in ones and twos; Kyle, 2026-12-28: "not many crab around"); the crab also looks harder and nearer for its ground (`spawn_tries` 32 and `spawn_min_m` 12 against the usual 8 tries from 24 m), so a shore has its crabs within a minute of the player coming instead of several (coordinator's pick for Kyle, 2026-12-28; Kyle can change the numbers), the lobster 0.25, so a lobster is a rare find.
- Herring come in schools of 10 to 14 (`group`); a species' `school` {`herd_m`, `spread_m`} overrides the herd numbers (`AnimalGroups.herd_num`), so a school keeps within 2.5 m of its leader where a deer herd keeps within 7 m, and bolts together like a herd.
  Cod come in twos and threes; flounder, crabs and lobster alone.
- Catching: the fish spear and harpoon as for any fish; hook and gorge lines catch cod and flounder; a net catches herring and flounder; the basket fish trap set in the sea catches edible crab, lobster and flounder (all scaled by the fish stock, which now includes the sea kinds).
- Butchery: cod gives 3 raw fish, fat, a bone and skins; herring 1 raw fish; flounder 1 raw fish and a skin; an edible crab is cracked into 3 raw crab, a lobster into 2 raw lobster.
  Raw crab and lobster carry the raw shellfish risk (`raw_risk`, `FoodPoisoning`) and roast or boil.
- Models: cod, herring, flounder, edible crab and lobster are small-voxel models in the animal's own shape and markings (`SeaModels`, Kyle, 2026-12-28; [textures-and-models.md](textures-and-models.md)); the crab and lobster scuttle with the rig's `crab` gait, and their carcasses lie flat (`LIE_FLAT`).

## Seaweed and shore plants

- Six patch species in `data/plants.json`, placed along every sea coast by `GenPlacement._place_sea` on three new `where`s (`SEA_WHERE`: metres out from the shore, depth over the bed, the bed it needs):
  - `sea_edge` (the first 5 m out, 0.4 to 1.1 m deep): bladderwrack and shore crabs under the weed.
  - `sea_sand` (sandy bed, up to 2.6 m deep, within 90 m): eelgrass meadows and sea lettuce.
  - `sea_gravel` (gravel bed, 0.9 to 6 m deep, within 200 m): kelp beds and dulse.
- E gathers them like any patch; they grow back after `regrow_days`.
- Growth stages, as land plants have them (asked for by Kyle, 2026-12-23: "we should add dif stages to the sea plant life"); months count from early spring (0) as in `PlantGrowth`:
  - Kelp, dulse and sea lettuce: young, grown, then winter (`dormant`, months 9 to 11): kelp's old blade worn to tatters with a pale new one at its foot, dulse short and pale, sea lettuce a few scraps; a winter stand gives one of its item (`dormant_gives`).
  - Eelgrass: young, grown, flowering with pale seed spikes (months 3 to 5), then winter, mostly brown, giving 2.
  - Bladderwrack: young, grown, then fruiting with swollen yellow-olive tips (months 0 to 3, spring to early summer).
  - A fifth of new patches start young (`young_share` 0.2); a young stand gives nothing yet ("too young").
  - Shore crabs have one stage.
- Dulse (dries on the rack), sea lettuce and kelp (dries on the rack) are food with greens; shore crabs give raw crab.
- Not food (Kyle, 2026-12-23: "lets add unedible plants as well"): eelgrass makes bedding (`eelgrass_bedding`, giving straw bedding) and thatch bundles (`thatch_bundle_eelgrass`) like straw and lines storage pits; bladderwrack and kelp are fertilisers for tilled plots (`data/soil.json`, potassium-rich) and go on the compost.
- Near models (voxel, `assets/models/voxel_plants.json`) and far sprites come from `tools/items/sea_life_art.py` and `tools/plants/far_sprites.py`; item ground models are in `assets/models/voxel_items_sea.json`.

## Starfish, clams and shells on the beach

Asked for by Kyle, 2026-12-24: "we need to add star fish ad clams", and "also shells around maybe one can be made into a knife for carving".
Kyle chose starfish, cockles and razor clams on a card and OK'd the model pictures ("Yes, build it").

- Four more patch species on two new `where`s in `GenPlacement.SEA_WHERE`:
  - `sea_flats` (sandy bed, 0.4 to 1 m deep, within 60 m): the sand a low tide bares; cockle beds and razor clam beds.
  - `sea_beach` (dry sand 0.5 to 8 m inland of the water's edge): shells washed up on the tide line.
  - Starfish lie on `sea_edge` with the bladderwrack and shore crabs.
- A cockle bed gives 4 raw cockles and a cockle shell by hand (E).
- A razor clam bed is dug (`dig` in `data/plants.json`, work 3): E refuses with the bed's own line (`dig.text`, read by `Gathering.gather_plant` and `dig_hint`), and a digging stick digs out 3 raw razor clams and a razor shell.
- Raw cockles and razor clams carry the raw shellfish risk (`raw_risk`) and roast or boil (`cooks_into`, `boils_into`), like mussels.
- Starfish give 2 starfish: not food, a fertiliser for tilled plots (`data/soil.json`, more nitrogen and phosphorus than the seaweeds) and compost.
- Shells on the tide line give 2 cockle shells, a razor shell and a mussel shell.
  - A cockle shell is the mussel shell's twin: it scrapes resin, peels bark and scoops ash.
  - A razor shell is a small knife (Kyle's carving knife): tool form `flake`, so it carves wood and bone (`carve` at 0.6 against a stone flake's 1.0), strips and butchers, wears out in 30 uses against a flake's 60.
    It can be picked up before knapping is learned.
  - Both crush into shell grit (1 a shell) on the crushing stone.
- Models (`plant.<species>_mature_1/2`, items in `assets/models/voxel_items_sea.json`, icons) from `tools/items/shellfish_art.py`.
- Every shellfish and shell is about twice life size (asked for by Kyle, 2026-12-28: "make all the shellfish and shells bigger"): a cockle 7 to 9 cm across, a razor shell 24 cm, a whelk 15 to 20 cm, a periwinkle 6 to 8 cm.
  Fewer shells lie in each bed, so a bed covers the same ground and stands no taller than its aim box; the food a bed gives and where beds grow are unchanged.
  Loose shells and picked shellfish on the ground are 1.9 times their old size (`BIG` in the two shellfish art scripts); the freshwater mussel's shell was that big already and is as it was.
  The shapes of all shells are in `tools/items/shell_shapes.py`.
- Checks in `tests/smoke_sea_life.gd` (`_shellfish`, and the shore patches in `_plants`).

## Fish habits: depth, bed and height in the water

Asked for by Kyle, 2026-12-24: "cod should be in deeper water to be more realistic", "move the cod deeper", "check the rest of the sea fish", "the fish is swimming where there is barely any water", and "we should have all the fish behave like their real life counterparts like we did with the cod".

- `FishHabits` (`scripts/gameplay/fish_habits.gd`) reads three optional keys on each water species in `data/animals.json`:
  - `depth_m` [min, max]: the water over the bed now, with the tide (`FishHabits.water_here`: the sea's from the generator's column data, fresh water from its cells), for spawning (`Animals.habitat_spot` asks `FishHabits.place`) and for every swimming step (`Animals._step_spot` asks `step_ok`: a fish won't swim into water too shallow or too deep for it, but may swim out of it toward its depth).
    Out at sea `water_here` takes the bed from the generator's height (`FishHabits.sea_bed`) when the two cells at it still say so (the bed's top cell solid, water over it), and looks down through the water cell by cell only where the bed was dug or built on, or the fish asks from below it; `Animals.water_spot` does the same.
    Looking down through 20 to 70 m of sea for every half metre of every way a fish might swim held frames 50 to 230 ms when porpoises fled (Kyle's slow sea, 2026-12-28; pull request 1116).
  - `swim_at` [day, night]: how high it keeps in the water, a share of the depth from the bed (day 06:00 to 20:00); set when it spawns.
  - `beds`: the beds a bottom species keeps to (`sand`, `gravel`, `rock`, `mud`, from the block under it, `bed_kind`).
- A fish in water the falling tide has made too shallow for it goes to the nearest water of its own depth within 32 m (`TideStrand._too_shallow`; the views ease it over); with none, it swims on and looks again a quarter hour later.
  One left on dry flats goes to its own water if any is near, otherwise to any water still standing (`TideStrand.refuge`).
- The sea species, like their real counterparts:
  - Cod: adults near the bottom in deep water, `depth_m` 20 m and more as real adults live; in a world whose sea is less than 1.5 times that deep at its deepest (main's sea, 13 m) they keep to 5 m and more instead (`shallow_sea_m`, `FishHabits.DEEP_ROOM`), so with the deep sea of pull request 663 they are at 20 m; keeping low (`swim_at` 0.15 by day, 0.25 at night).
  - Herring: open water at least 3 m deep, low by day and near the surface at night, as schools rise after dark (`swim_at` 0.3, 0.8).
  - Flounder: on sand or mud, 0.5 to 20 m, feeding at night and lying still by day (`active` 17:00 to 09:00).
  - Edible crab: on rock, gravel or sand, at least 1 m, out foraging at night (18:00 to 07:00).
  - Lobster: on rock or gravel, at least 2 m, out at night (19:00 to 06:00), hidden by day.
  Outside its active hours an animal rests: it flees later, and traps don't catch it then.
- Not built: young cod in the kelp shallows (question 3851); fish moving up or down after they spawn as day turns to night (question 3852); seasonal moves inshore and offshore (question 3853).
- Checks in `tests/smoke_sea_life.gd` (`_habits`).

## Sea biomes: kelp forests, seagrass meadows and mussel beds

Asked for by Kyle, 2026-12-24: "can we add dif sea biomes lie kelp forests in deep water".

- `SeaBiomes` (`scripts/world/sea_biomes.gd`) says where each biome lies, from the seed alone (a smoothed value noise on `WorldGenerator.hash3`), so the generator's column workers and the plant placement agree.
- Rocky reefs (`SeaBiomes.is_reef`): patches about 44 m across, from 12 m out from the shore, in water 2 m deep or more; the generator leaves the bed there as bare rock from `Geology` (soil 0, a whole block on top), not sand or gravel.
  No new block state.
- Kelp forests: kelp grows only on the reefs now (`where` "sea_reef", `GenPlacement.SEA_WHERE`, bed `ROCK_BED`), thick (density 0.06, patch cover 0.8), 2 to 24 m deep; about seven times as many stands as before along a coast.
  Edible crabs keep to rock, gravel and sand and lobsters to rock and gravel (`beds`), so they find the reefs; adult cod hunt over them.
- Seagrass meadows (`SeaBiomes.in_meadow`): eelgrass grows only in its meadow patches on sand 0.4 to 4 m deep, from 3 to 140 m out (`where` "sea_meadow"), thick (density 0.2, patch cover 0.85); flounder keep to the sand round them.
- Sea mussel beds (`sea_mussel_bed`, `where` "sea_rocks"): blue mussels on rock or gravel 0.4 to 2 m deep within 40 m of the shore, bared at low water; E gives 4 raw sea mussels (`sea_mussels_raw`) and a mussel shell.
  Raw sea mussels carry the raw shellfish risk and roast or boil into the same roasted and boiled mussels as freshwater ones.
  They have their own model: blue-black mussels packed in clumps over a low rock (Kyle OK'd the pictures, "build it").
- More shellfish to eat, in clusters (asked for by Kyle, 2026-12-24: "lets add more shell fish you can eat", "clams", "clusters"; Kyle OK'd the pictures, "build it"), each risky raw and roasting or boiling:
  - Oyster clusters (`oyster_bed`, `where` "sea_oyster": rock or gravel 0.4 to 6 m deep, 4 to 150 m out): native flat oysters grown together on old shells; 3 raw oysters and an oyster shell (a scraper and ash scoop, crushing into 2 shell grit).
  - Periwinkles (`periwinkles`, on the low-water rocks with the mussels): 6 raw periwinkles.
  - Whelks (`whelks`, on gravel out in the sea): 2 raw whelks.
  - Queen scallops (`scallops`, in the seagrass meadows): 3 raw scallops and a scallop shell (a scraper and ash scoop).
  - Soft-shell clams (`soft_clams`, on sandy shallows): dug with a digging stick (`dig`), 3 raw clams.
- Models, items and icons from `tools/items/shellfish_beds_art.py` (pictures 10 and 11 shown to Kyle); far sprites from `tools/plants/far_sprites.py`.

## Shellfish farming: mussel poles and oyster beds

Asked for by Kyle (2026-12-24, "maybe add the ability to farm some type of shellfish like muscle farms"); mussel poles and oyster beds chosen for him (question 93716).
First draft (`ShellfishFarms`, `scripts/gameplay/shellfish_farms.gd`, a registered system with a `place_on` hook and a right-click line).
- A **mussel pole**: right-click a stake onto sand or gravel in the sea shallows (or down through the water over it), within 60 m of the shore, where 0.3 to 1.6 m of water stands over the bed.
  It becomes a plant stand of species `mussel_pole` (where `farmed`: never generated), young at first; after its `regrow_days` (14) of growing weather it is mature and clothed in mussels.
  E picks 8 sea mussels and a shell; the pole stays and grows them again from young.
- An **oyster bed**: right-click with four oyster shells onto gravel, sand or rock up to 3.1 m deep: species `oyster_cultch`, slower (21 days), 5 oysters and a shell a picking.
- Holding the left mouse button pulls either up (`Uprooting`): a species' `uproot.gives` (the stake, the four shells) comes back with whatever is on it, so nothing is gained by setting out and taking back.
- Growth, the seasons (nothing grows in winter), picking, regrowth, the views and saving are the plant framework's; no new entity type and no save version change.
- Refusals say why: too far out, too dry at low water, too deep, the wrong bed, something already growing there.
- Models from `tools/items/shellfish_beds_art.py --write-farms` (picture 12 shown to Kyle): a 1.3 m stake with spat specks when young and clumps of mussels up to about 0.9 m when grown; old shells with spat, then an oyster cluster.
- Not built: seeding a pole with spat from a wild bed, ropes hung from rafts, storms tearing poles loose, a lease or tending.
- Checks in `tests/smoke_sea_life.gd` (`_biomes`, and the beds in `_plants`).

## At low water

Asked for by Kyle, 2026-12-23, after trying the tide: "when the tide goes out the animals stay on the beach", and "when the tide goes out can we make the plants lay down that are not in the water anymore, like real life".

- Sea animals never spawn or step into the sea cells the tide has left (`Animals._water_at` asks `Sea.water_left`).
- One the tide leaves behind (`TideStrand.step`, before everything else in `Animals.step`) makes for the nearest spot within 16 m where it could spawn (`Animals.habitat_spot`): crabs and the lobster (`tide_walks` in `data/animals.json`) walk there over the flats at their walking pace, fish are moved there at once (they went out with the water) and the view eases them over.
- Kelp, dulse, sea lettuce, eelgrass and bladderwrack (`low_tide_lies` in `data/plants.json`) stand no higher than the water holds them, at any tide (Kyle, 2026-12-24: "the plants should stay at the top of the water not past it"): `Sea.plant_reach` is the water over the plant's foot less a hand (`PLANT_UNDER_M`), read from the generator's column data (`Sea.depth_generated`) so drawing never fills land.
  Near, the model is bent (`SeaweedDroop`; Kyle, 2026-12-23: "maybe instead of flipping it we can make this model droop"): below the surface it stands as it grows, and every part that would reach above lies along the surface outward from the holdfast, each frond its own way, as a kelp canopy floats, sinking a little as it goes out so it never domes up through the water, but never lower than 3 cm over its foot (`ON_BED`), so out of the water it lies on top of the sand instead of in it (Kyle, 2026-12-28); in water under 0.2 m (the film a low tide leaves on the flats) it lies flat on the bed, and from there to 0.6 m it rises with the water; deeper its top keeps 0.25 m under the surface (`Sea.PLANT_UNDER_M`, was 0.08: a tall kelp's canopy showed on top of the water while the tide fell, since the views redraw seaweed only each tenth of a metre and the swell dips the surface; Kyle, 2026-12-28: "make it be like the other ones under the water barely"), so the flood lifts it smoothly (`Sea.reach_in`; Kyle, 2026-12-26: eelgrass stood up on bare sand at low tide) (`LIFT` -0.03; Kyle, 2026-12-25: "the plant is not flat with the water"); out of the water the surface is the bed, so it slumps open on the sand ("these plants need to lay down more flat"; Kyle of the droop: "looks way better").
  One bent mesh per eighth of the plant's height the water holds up, built from the plant's own model, only for plants near the camera; the step is rounded down so it never reaches above the water.
  Far, its sprite tips over as a whole until its top meets the surface, its breadth flat (`Sea.plant_lean`, `Sea.lean_basis`).
  The tiles that hold such plants are drawn again whenever the tide has moved 0.1 m (`EntityViews._tide_tiles`).
- Checks in `tests/smoke_sea_life.gd` (`_low_tide`).

## Not built

- Sea mammals and big sea animals are in `docs/design/sea-animals.md`.
- Mackerel; a crab creel of its own (the basket fish trap does the job); seals, sea mussels, oysters and limpets, which Block's shore biomes plan keeps for the rocky shore and salt marsh (`docs/roadmap/biomes.md`); underwater looks of their own.
- Cockle and razor shells as pottery filler, like a mussel shell (question 4111).
- Open questions: 3040 to 3043 in `docs/questions/q3040-sea-life.md`, 4110 to 4112 in `docs/questions/q4110-shellfish.md`.
- Open questions on fish habits: 3850 to 3853 in `docs/questions/q3850-fish-habits.md`.

Field guide entry "Sea life"; tests in `tests/smoke_sea_life.gd`; save version 59 (starfish, clams and shells: 85).
- Land animals keep off the sea (Kyle, 2026-12-24: "normal animals are spawning on the beaches", "runing under water"). They never spawn on a sand beach (`Animals.on_beach`), and they treat the sea's blocks as water at any tide (`Animals._wet_for_land`), so the flats the tide leaves are not theirs to walk on.
