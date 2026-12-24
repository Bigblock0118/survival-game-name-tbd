# Sea life (current design)

Asked for by Kyle (2026-12-23): fish for the sea, crabs and lobsters, edible seaweed, plants that aren't food, and fish that school in real life swimming in schools.
Kyle chose the recommended list ("all recommended", 2026-12-23); mackerel, an optional extra, was left out.
This is how it works now, a first draft built on the sea (`docs/design/sea.md`).
When a branch changes this system, it updates this file in the same pull request.

## Fish and shellfish

- Five sea species in `data/animals.json`: cod, herring, flounder, edible crab and lobster, all habitat `water`.
- `waters` says which water a fish lives in: `fresh` (lakes, rivers, streams; the default), `sea` (out at sea, `Sea.at`) or `both` (the eel).
  `Animals.in_waters` checks it for spawning (`Animals.habitat_spot`) and for trap catches (`Traps.lives_here`), so trout, pike and perch no longer spawn or bite in the sea, and the sea kinds only there.
- `bottom` species (flounder, crabs, lobster) rest a hand above the bed (`Animals.bed_spot`) and follow it up and down as they move (`Animals._step_spot`), instead of keeping one depth.
- `spawn_chance` is the share of spawn attempts that go ahead: the edible crab 0.5, the lobster 0.25, so a lobster is a rare find.
- Herring come in schools of 10 to 14 (`group`); a species' `school` {`herd_m`, `spread_m`} overrides the herd numbers (`AnimalGroups.herd_num`), so a school keeps within 2.5 m of its leader where a deer herd keeps within 7 m, and bolts together like a herd.
  Cod come in twos and threes; flounder, crabs and lobster alone.
- Catching: the fish spear and harpoon as for any fish; hook and gorge lines catch cod and flounder; a net catches herring and flounder; the basket fish trap set in the sea catches edible crab, lobster and flounder (all scaled by the fish stock, which now includes the sea kinds).
- Butchery: cod gives 3 raw fish, fat, a bone and skins; herring 1 raw fish; flounder 1 raw fish and a skin; an edible crab is cracked into 3 raw crab, a lobster into 2 raw lobster.
  Raw crab and lobster carry the raw shellfish risk (`raw_risk`, `FoodPoisoning`) and roast or boil.
- Models in `AnimalModels` (`_cod`, `_herring`, `_flounder`, `_crab`, `_lobster`) with coats made by `tools/items/sea_life_art.py`; crabs (oval domed shell with a scalloped front edge, four jointed legs a side fanned forward and back, heavy black-tipped claws; reworked after Kyle's look, 2026-12-23: "work on the crabs more") and the lobster scuttle with the rig's `crab` gait, and their carcasses lie flat (`LIE_FLAT`).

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

## At low water

Asked for by Kyle, 2026-12-23, after trying the tide: "when the tide goes out the animals stay on the beach", and "when the tide goes out can we make the plants lay down that are not in the water anymore, like real life".

- Sea animals never spawn or step into the sea cells the tide has left (`Animals._water_at` asks `Sea.water_left`).
- One the tide leaves behind (`TideStrand.step`, before everything else in `Animals.step`) makes for the nearest spot within 16 m where it could spawn (`Animals.habitat_spot`): crabs and the lobster (`tide_walks` in `data/animals.json`) walk there over the flats at their walking pace, fish are moved there at once (they went out with the water) and the view eases them over.
- Kelp, dulse, sea lettuce, eelgrass and bladderwrack (`low_tide_lies` in `data/plants.json`) stand no higher than the water holds them, at any tide (Kyle, 2026-12-24: "the plants should stay at the top of the water not past it"): `Sea.plant_reach` is the water over the plant's foot less a hand (`PLANT_UNDER_M`), read from the generator's column data (`Sea.depth_generated`) so drawing never fills land.
  Near, the model is bent (`SeaweedDroop`; Kyle, 2026-12-23: "maybe instead of flipping it we can make this model droop"): below the surface it stands as it grows, and every part that would reach above lies along the surface outward from the holdfast, each frond its own way, as a kelp canopy floats; out of the water the surface is the bed, so it slumps open on the sand ("these plants need to lay down more flat"; Kyle of the droop: "looks way better").
  One bent mesh per eighth of the plant's height the water holds up, built from the plant's own model, only for plants near the camera; the step is rounded down so it never reaches above the water.
  Far, its sprite tips over as a whole until its top meets the surface, its breadth flat (`Sea.plant_lean`, `Sea.lean_basis`).
  The tiles that hold such plants are drawn again whenever the tide has moved 0.1 m (`EntityViews._tide_tiles`).
- Checks in `tests/smoke_sea_life.gd` (`_low_tide`).

## Not built

- Mackerel; low-tide gathering (shellfish on the bared flats); a crab creel of its own (the basket fish trap does the job); seals, mussels, oysters, limpets and cockles, which Block's shore biomes plan keeps for the rocky shore and salt marsh (`docs/roadmap/biomes.md`); underwater looks of their own.
- Open questions: 3040 to 3043 in `docs/questions/q3040-sea-life.md`.

Field guide entry "Sea life"; tests in `tests/smoke_sea_life.gd`; save version 59.
