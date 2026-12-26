# The northern mixed forest and the taiga (started by Kyle, 2026-12-24)

Part of the plan in `ROADMAP.md`.
Number 4 on Block's ranked biome list (`docs/roadmap/biomes.md`, "Northern forests by latitude: mixed forest, then taiga").
Kyle asked to build it on 2026-12-24; Block has no branch for it.
Its open choices are questions 4400 to 4409 (`docs/questions/q4400-taiga.md`).
The design as built is in `docs/design/taiga.md`.

## Decided

- Kyle builds the biomes (Block, 2026-12-23).
- It lies outside the first 1024 m map (Block, question 2502 (a)), follows latitude as a climate biome (question 2501 (a)), blends at its edges over tens of metres (question 2508 (a)) and brings only the animals it needs (question 2507 (a)).
- That it is built now: Kyle, 2026-12-24 (picked from the overnight job list).
  How each part works is this branch's suggestion, built to each open question's recommended option.

## First draft on main (pull request 935, which carried Kyle's trees pack, pull request 901, with pull request 743)

- **Where:** the northern mixed forest is a belt from about 10,000 to 13,000 blocks north of the start, and the taiga runs from 13,000 blocks north to the border (decided by Block, question 4400, 2026-12-26, on the climate bands of `docs/roadmap/far-world.md`; built in pull request 910); both are 0 everywhere in the temperate band.
  They were first built from 5 and 15 degrees, about 1,000 and 3,000 blocks north.
  `WorldGenerator.biome_at` answers `"mixed_forest"` and `"taiga"` (and `Wind.biome_at`, its cached copy); the Surroundings panel names them.
- **Trees:** in the mixed forest more and more of the oaks, elms and yews give way to spruce, pine and birch going north; the taiga is spruce, pine, birch and larch, on the hills as in the valleys (question 4401).
- **Larch:** a new built tree (`TreeModels._larch`): a tall straight trunk with reddish scaly bark, a narrow open cone of level branches hung with soft light green tufts, gold in autumn and bare in winter (season look code 11, shared with the hornbeam), with its own bark, leaves, leaf card and end grain (`tools/trees/larch_textures.py`) and wood (hard, resinous and lasting outdoors; a hot fuel that spits).
- **Ground plants:** lingonberry (evergreen, red berries from late summer into winter that keep for weeks), bilberry (now on the taiga's floor as well as the moor), cloudberry on wet ground by the taiga's waters (amber berries in midsummer) and reindeer lichen (tinder; slow to grow back), with voxel models for every stage, far pictures, items, icons and ground models (`tools/plants/taiga_models.py`, `tools/items/taiga_art.py`).
- **South plants keep out:** wild einkorn and barley, blackberry, elder and ramsons are gone in the taiga (question 4403).
- Beavers dam the northern forests' streams as in the lowland forest.
- **Animals:** elk, lynx and capercaillie, kept to the northern mixed forest and the taiga (Block, question 2507: each biome brings only its own animals), with models, coats, hide and fur chains, tracks, stocks and first-draft sounds (questions 4405 to 4407).
- A field guide page, "The northern forests and the taiga".

## Next

- Kyle's look at the previews and on his graphics card; the larch's far views after that (question 4409).
- Not built: their own sounds (the elk, lynx and capercaillie borrow the red deer's, fox's and grouse's, pitched down), the capercaillie's spring lek (question 4407 (b)), a taiga floor block (question 4402), fewer boar and roe deer and shorter trees in the far north (question 4408), lichen as food or fodder (question 4404).
- Tundra beyond the taiga is number 8 on Block's list, not part of this.
