# Fens and raised bogs

How it works now (first draft on main, pull request 556; an early draft like every mechanic).
Number 2 on Block's biome list (`docs/roadmap/biomes.md`); the plan and its open questions are in `docs/roadmap/fen-and-bog.md`.
Where they form was decided by Kyle (question 3101 (a)), the flat moss block too (question 3109 (a)); the numbers below are a first draft (question 3102 is open).

- **Which lakes:** `Fens.of_basin(b, seed)` answers from the seed alone whether basin `b`'s lake lies in a fen: about 4 in 10 north of the start, 1 in 4 south (`CHANCE_NORTH`, `CHANCE_SOUTH`).
  Never the start basin, a sea, or a lake whose fen could reach into the first 1024 m map (Block, question 2502).
- **A fen** is a ring of flat ground round the lake, 30 to 110 m out from the shore (`W_LO`, `W_HI`), its width wandering with the direction from the lake's middle (`Fens.width`).
  The ground lies at the lake's bank level out to the fen's edge and rises to the land round it over 30 m (`BLEND`), so its edge blends (Block, question 2508).
  Valleys of the rivers and streams that cross it stay as they were.
- **Ground:** grass in the fen, with bare peat (the moor's `peat`) half a metre lower in its wet hollows, picked by noise (`PEAT_FROM`).
- **A raised bog:** a fen at least 70 m wide (`BOG_FROM`) holds one on one side: a lobe of `bog_moss` over four blocks of peat, up to a metre above the fen (`BOG_RISE`), with a ragged edge.
  `bog_moss` is a full block with no half block and sits among the generator's first 64 block states.
  It is the only soft ground (`docs/design/soft-ground.md`); the fen's grass and peat walk as usual.
- **Where it is read:** `WorldGenerator._column_data` asks `Fens.of_pond` once per pond of a chunk column (static, worker-safe) and shapes the ground in its ponds loop; `fill_column` and `gen_block` put peat under the moss.
  Placement asks `WorldGenerator.fens_near(x, z)` (kept per region) and then `Fens.share_in` or `Fens.shore_in` per column.
- **Trees:** none on moss or peat (neither is grass); on the fen's grass about 9 in 10 don't grow (`TREES_LOST`) and the rest are small birches.
- **Plants** (`data/plants.json`; what they give: Kyle, question 3104 (a)): tussock sedge (4 cut grass) and bog myrtle (3 bog myrtle leaves) on the fen's grass (`where` `fen`), cranberry on the bog's moss (`bog`; 4 cranberries when fruiting in autumn), bogbean on grass or clay within 7 m of the fen lake's shore (`bog_pool`).
  Bogbean is `look_only`: a plant that gives nothing, which `GameData` allows only with that key; E on it answers "nothing on it to gather".
  Cranberries eat, dry and mash like other berries and keep 240 h before they start to spoil.
  The two new items' icons are ChatGPT's; so are their ground models (`assets/models/voxel_items_bog.json`).
- **Bog iron** (Block, 2026-12-27, Kyle's question 3105 (a); first draft on main, pull request 995): in patches (`IRON_FROM`, a noise), a peat hollow's soil is `IRON_SOIL` (4) instead of 3: three blocks of peat on one of `bog_iron`, written as the column's lowest soil block (`fill_column`'s `low`, and `gen_block`).
  `bog_iron` is a hard crust (harvest `stone`) that only a bronze or iron pick breaks (`IronGate`; Block, question 107101, 2026-12-28) into `loose_bog_iron`, collected as the `bog_iron_ore` item (`data/items/bog_iron.json`); the bloomery takes it, raw or roasted (`roasted_bog_iron`), as a leaner charge than limonite (`data/metal.json`).
- **Not built:** the dead bog pine (question 3107), uses for bog myrtle leaves, dark pool water (question 3103), pools on the bog, bog oak (question 3106), a biome name for wind and animals, the fen's own field guide page (bog iron has one).
- **Decided (Block, on cards, 2026-12-24; not built):** dark, peat-stained pool water (3103), bog oak as a rare find in the peat (3106), the dead bog pine can be felled for dry wood (3107), brushwood bundles as a trackway too (3108). The look is right as shown (3100), and basins are mostly 60 to 150 m, a few up to 400 m (3102).
- **Saves:** generation changes beyond the first map, so `SaveSystem.VERSION` is bumped; the generation golden file's fingerprint (the first 1024 m) is unchanged.
- **Checks:** `tests/smoke_fen.gd` (which lakes, flat ground, peat, the bog's moss over peat, trees, the plants on their ground and what they give), `tests/smoke_soft_ground.gd`, `tests/smoke_bog_iron.gd` (bog iron under some hollows' peat, the filled chunk and the generator agreeing, none in the first map).
