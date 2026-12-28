# The granite moor (current design)

Part of "Current design" in `CLAUDE.md`. This is how the game works right now: an early draft that may change.
Planned by Block (2026-12-23, `docs/roadmap/biomes.md`, questions 2500 to 2517) and built by Kyle (Block, 2026-12-23: "kyle is building these for now"); first draft on main (pull request 535).
When a branch changes this system, it updates this file in the same pull request.

- **Where:** a world has one nearby granite dome, or two (`Geology.domes`, from the seed alone): the first 2 to 5 km from the middle of the first map, the second (half of all worlds) 3.5 to 7 km away on roughly the other side.
  Distant moors (Block, 91004, first draft on main (pull request 996)) use one candidate region per 16 by 16 regions. The seed picks its coordinates independently of exploration order. Reject candidates whose widest edge reaches inside 8 km, whose centre belongs to a sea basin or whose region has a vent. Spacing and distance await playtesting (99601).
  Each region tests its own tile. Basin streams check only the owning cell and its neighbours. Panning checks tiles within reach of the upstream walk. F6 expands its search until the best dome is closer than anything outside the search square.
  None is in the first map (questions 2502 and 2506 (a)), and a dome never shares its 512 m region with a volcanic field.
  A dome is 140 to 185 m in radius with a wandering edge, and lies inside one region with that edge (`Geology.dome_of`, `moor_in`), so a column needs only its own region's dome, as with volcanic fields.
- **Rock (question 2510 (a)):** inside a dome the granite stands up through the beds (`Geology.rock`, `DOME_LIFT`): `Geology.column` gives the dome's strength as a negative third number (a volcanic field's is positive; a region has one or the other).
- **Ground:** `WorldGenerator._column_data` raises a rolling upland about 10 m above the land round it (`MOOR_RISE`, `MOOR_ROLL`).
  Its top is the `heath` block on two blocks of soil over the granite (one block showed the rock at every half step), and hills under a dome are worn down to a broad swell (`MOOR_HILL`); `heath` digs like grass (loose dirt) and shows dirt on its sides.
  The heath is turf one block deep, like grass: the soil under it is dirt (`fill_column` and `gen_block` in `WorldGenerator`), since with heath under heath every block down a step showed its green edge again (reported by Kyle from his PC, 2026-12-23; save version 67).
  The edge is a ragged band where heath and grass mix (question 2508 (a); `MOOR_EDGE`, `MOOR_EDGE_BAND`).
- **Biome (decided by Kyle, question 3333 (a), 2026-12-23):** the heath and peat of a dome are the biome "moor" (`WorldGenerator.on_moor`, `biome_at`, `Wind.biome_at`), shown as "Granite moor" on the Surroundings panel.
  It is open hill ground: the wind takes it as open, like the plains (`Wind.OPEN_BIOMES`), and animals of the `hills` habitat (wild goats and sheep) live on it (`Animals.on_hills`).
  Its peat is firm ground, not bog ground (decided by Kyle, question 3331 (b)).
- **Tors and boulders:** three to five tors stand on the high ground round the dome's middle (`Geology.tors`), each a few stacks of rounded granite slabs laid a little off each other, in half-metre steps (`Geology.tor_height`); they are bare rock columns, so they have no overhangs.
  Single boulders of bare granite lie scattered over the upland (`MOOR_BOULDERS`).
- **Peat (question 2514 (b)):** wet hollows on the dome dip a little and hold `peat` two blocks deep (`MOOR_PEAT_FROM`, `MOOR_PEAT_DIP`).
  Peat is cut like other soil: loosened cell by cell (digging stick or spade) into `cut_peat`, a loose block, and each cell scooped up as a wet `peat_turf`.
- **Peat turves and the peat stack (question 2517 (a)):** peat is its own material category with two conditions, wet and dry (`data/materials.json`), and a curing rule: 72 game hours, only stacked.
  A peat stack is a woodpile of turves: a turf starts one (`starts_pile` on the item, `Woodpiles.starts_pile`), more go on it, rain on it pauses the drying as it does for wood, and it reads and draws as a peat stack while it holds only peat (`Woodpiles.is_peat_stack`: dark turves, paler as they dry).
  On a fire a turf is a fuel piece: wet it has under a third of its heat and counts as damp (`Fires.piece_dry` goes by the material's own category); dry it burns about a game hour at about two thirds of birch's heat (first draft numbers).
  Its smoke for the smokehouse is not built.
- **Plants (question 2513 (a)):** heather, bilberry, gorse and bracken grow on heath (`where: moor`) and cotton grass on peat (`where: moor_wet`), placed by `GenPlacement` like other wild plants; no trees grow on heath or peat.
  Each has voxel models in two looks a stage and far sprites: Codex's photo-informed models, approved by Kyle (pull request 576), made by `tools/plants/moor_models.py`, which `tools/plants/plants_voxel.py` calls for these five, with far sprites from `tools/plants/far_sprites.py`: heather flowers mauve in late summer and early autumn and is bronze in winter, bilberry flowers in spring and fruits in mid and late summer, gorse flowers in spring with a few flowers all year and stays green, bracken is green in summer and rust from autumn, cotton grass carries its white tufts from late spring to mid summer.
  A plant's `density` may now be above 1 (up to 8) for plants that cover their ground: heather stands at about a tenth of the dome's ground (decided by Kyle, question 3330 (a), until it has been measured on Low).
- **Stream tin (question 2511 (a); first draft numbers in `data/metal.json` "tin"):** thin veins of tin stone lie in a band just inside a dome's edge (`Panning.tin_vein`), and `Panning.tin_richness` follows the current upstream from a bed, as copper's `richness` does, summing the veins it passes; it reads only the generator's data and is 0 at once when no dome is near.
  A panful from such a bed adds a line about heavy black grains to its reading and leaves `tin_sand` (black tin sand); a sluice catches it too (its `tin` count, taken with the rest of the catch).
  Carrying two or more handfuls, the next panful in any water washes two down to one `tin_stone` (`Panning.wash_tin`); crushed ore is still washed first.
- **The dome's own stream (decided by Kyle, question 3334 (a), 2026-12-23):** `Basins._add_dome_streams` gives each dome a stream of its own, laid with its basin's channels: it rises by the wettest hollow on the side it runs off, a quarter to half way out from the middle, and runs to the nearest point of the basin's nearest river or stream.
  No stream is added where water already crosses the dome's middle (a channel within three tenths of its radius), or when no clear course under 1,100 m is found.
  Its water level follows the dome's own rise (`WorldGenerator.moor_lift`) and never stands above the lowest ground upstream of a point or 16 m to its sides (`DOME_BANK`), so it cuts a gully where a rise lies below a hollow.
  Over six seeds, four domes got a stream and four already had water across them.
  Tin stone is smelted in the shaft furnace into tin ingots (`docs/design/copper-working.md`, pull request 574).
- **What the plants give (first draft numbers):** heather gives `heather`, green when pulled, which dries in a woodpile (12 game hours) into fast kindling; gorse gives `gorse`, its dead dry stems, kindling that burns as fuel once the fire is going, hotter than any tree here and gone in a quarter of a game hour; bilberry gives `bilberries` in fruit, a berry like the others (dried, mashed); bracken gives `bracken`; cotton grass gives `cotton_grass` while in seed, two of which rub into a tinder bundle (the builder's suggestion, open question 3335).
  Heather and gorse are materials of their own category, `brush` (green, dried, dead and dry), so they season in a woodpile and burn by their own moisture but are never ranked as a wood for tools.
  Eight heather or eight bracken make `heather_bedding` or `bracken_bedding`, laid as a two-block bed (`heather_bed`, `bracken_bed`) as good as straw in this draft.
  Heather thatch, the heather and bilberry dyes and bracken ash are not built.
  Icons and ground models: `tools/items/moor_art.py` (`assets/models/voxel_items_moor.json`, `VoxelItems.VOXEL_MOOR`); the bed and cut peat textures come from `tools/ground/moor_textures.py`.
- **Textures:** `heath_top`, `heath_side`, `peat_top`, `peat_side` and `cut_peat` are Codex's ground art, approved by Kyle (pull request 576), made by `tools/ground/moor_ground_art.py` (which `tools/ground/moor_textures.py` runs for those seven files; the beds still come from `moor_textures.py`).
- **Cost:** the dome is read once per column on the generator's workers; playing costs nothing new.
  Save version 63 (main is at 62; the open sea life, wildwood and floodplain branches hold 59 to 61): four new block states sit among the generator's first 64 (`BlockRegistry.IDENTITY_MAX`), shifting the later states, and ground and plants beyond the first map change; the first map's generation fingerprint is unchanged.
- **Getting there for testing:** the F6 panel's Player page has "To the nearest granite moor (flying)", which sets you above the middle of the nearest dome with flying on (`main.gd` "to_moor").
  The jump makes and draws the land there behind the loading screen, as a load does (`main.gd` `_jump_far`, used by the sea shore jump too): without it the first frames after the jump made it all at once and the game froze (reported by Kyle, 2026-12-23).
- **The old tin camp:** each moor has one ruined tinners' camp by a stream, with a washing trough to mend (`docs/design/tin-camp.md`).
- **Checks:** `tests/smoke_moor.gd` (nearby generation), `tests/smoke_far_moors.gd` (distant tin) and `tests/smoke_moor_gives.gd` (items, fuel, beds, peat cutting and the peat stack).
- **Not built** (next steps in `docs/roadmap/biomes.md`): heather thatch, dyes, peat smoke, a field guide picture, birch and rowan in the gullies (question 3332 (a): later, with a rowan model); Kyle's answers to questions 3330 to 3335 are in `docs/questions/q3330-granite-moor-build.md`.
