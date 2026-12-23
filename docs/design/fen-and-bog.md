# Fens and raised bogs

How it works now (first draft on branch `claude/project-thread-0al905`, pull request 556; an early draft like every mechanic).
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
- **Plants:** `GenPlacement` knows the places `fen`, `bog` and `bog_pool`, but the five bog plants are not in `data/plants.json` yet (question 3104), so a fen shows only the marsh plants every lake has.
- **Not built:** the bog's own plants, dark pool water (question 3103), pools on the bog, bog iron and bog oak (questions 3105, 3106), a biome name for wind and animals, the field guide page.
- **Saves:** generation changes beyond the first map, so `SaveSystem.VERSION` is bumped; the generation golden file's fingerprint (the first 1024 m) is unchanged.
- **Checks:** `tests/smoke_fen.gd` (which lakes, flat ground, peat, the bog's moss over peat, trees), `tests/smoke_soft_ground.gd`.
