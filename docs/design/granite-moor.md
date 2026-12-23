# The granite moor (current design)

Part of "Current design" in `CLAUDE.md`. This is how the game works right now: an early draft that may change.
Planned by Block (2026-12-23, `docs/roadmap/biomes.md`, questions 2500 to 2517) and built by Kyle (Block, 2026-12-23: "kyle is building these for now"); first draft on branch `claude/project-thread-s7iess` (pull request 535).
When a branch changes this system, it updates this file in the same pull request.

- **Where:** a world has one granite dome, or two (`Geology.domes`, from the seed alone): the first 2 to 5 km from the middle of the first map, the second (half of all worlds) 3.5 to 7 km away on roughly the other side.
  None is in the first map (questions 2502 and 2506 (a)), and a dome never shares its 512 m region with a volcanic field.
  A dome is 140 to 185 m in radius with a wandering edge, and lies inside one region with that edge (`Geology.dome_of`, `moor_in`), so a column needs only its own region's dome, as with volcanic fields.
- **Rock (question 2510 (a)):** inside a dome the granite stands up through the beds (`Geology.rock`, `DOME_LIFT`): `Geology.column` gives the dome's strength as a negative third number (a volcanic field's is positive; a region has one or the other).
- **Ground:** `WorldGenerator._column_data` raises a rolling upland about 10 m above the land round it (`MOOR_RISE`, `MOOR_ROLL`).
  Its top is the `heath` block on two blocks of soil over the granite (one block showed the rock at every half step), and hills under a dome are worn down to a broad swell (`MOOR_HILL`); `heath` digs like grass (loose dirt) and shows dirt on its sides.
  The edge is a ragged band where heath and grass mix (question 2508 (a); `MOOR_EDGE`, `MOOR_EDGE_BAND`).
- **Tors and boulders:** three to five tors stand on the high ground round the dome's middle (`Geology.tors`), each a few stacks of rounded granite slabs laid a little off each other, in half-metre steps (`Geology.tor_height`); they are bare rock columns, so they have no overhangs.
  Single boulders of bare granite lie scattered over the upland (`MOOR_BOULDERS`).
- **Peat (question 2514 (b)):** wet hollows on the dome dip a little and hold `peat` two blocks deep (`MOOR_PEAT_FROM`, `MOOR_PEAT_DIP`).
  Cutting, stacking and burning peat are not built yet.
- **Plants (question 2513 (a)):** heather, bilberry, gorse and bracken grow on heath (`where: moor`) and cotton grass on peat (`where: moor_wet`), placed by `GenPlacement` like other wild plants; no trees grow on heath or peat.
  Each has voxel models in two looks a stage and far sprites (`tools/plants/plants_voxel.py`, `tools/plants/far_sprites.py`): heather flowers mauve in late summer and early autumn and is bronze in winter, bilberry flowers in spring and fruits in mid and late summer, gorse flowers in spring with a few flowers all year and stays green, bracken is green in summer and rust from autumn, cotton grass carries its white tufts from late spring to mid summer.
  A plant's `density` may now be above 1 (up to 8) for plants that cover their ground: heather stands at about a tenth of the dome's ground (open question 3030).
  The plants give nothing yet.
- **Textures:** `heath_top`, `heath_side`, `peat_top` and `peat_side` (`tools/ground/moor_textures.py`), built on the game's grass and dirt drawings.
- **Cost:** the dome is read once per column on the generator's workers; playing costs nothing new.
  Save version 49: four new block states sit among the generator's first 64 (`BlockRegistry.IDENTITY_MAX`), shifting the later states, and ground and plants beyond the first map change; the first map's generation fingerprint is unchanged.
- **Checks:** `tests/smoke_moor.gd`.
- **Not built** (next steps in `docs/roadmap/biomes.md`): what the plants give and their items, peat cutting, the peat stack and peat fuel, the field guide page, stream tin, tin smelting; open questions 3030 to 3034 (`docs/questions/q3030-granite-moor-build.md`).
