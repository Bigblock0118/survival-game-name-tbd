# Rock and soil traits (current design)

Part of "Current design" in `CLAUDE.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- Rock (world generation phase 2, first draft; Block, questions 36 and 162): `Geology` gives granite, then beds of sandstone, shale and limestone with chert, folded and broken by one fault per 512 m region (kept inside it), with copper ore (malachite) along faults and at the sandstone-shale contact; static and stateless, so workers call it (`Geology.noises` per thread, `Geology.ids` looked up once).
  Volcanic fields (Block, 2026-12-20, when he chose volcanic rock among the new knappable stones): `Geology.vent_of` gives a region a field 70 to 120 m across with a ragged edge (one in three regions; in the first map exactly one of the three regions away from the start, never the start's own).
  `Geology.volcanic` says how deep into a field a column lies (0 at the edge, 1 at the vent); `Geology.rock` puts basalt under the ground there, 2 blocks thick at the edge and 12 at the vent, with obsidian scattered in its top 3 blocks where the field is strongest.
  `WorldGenerator._column_data` raises the field into a low rise (`VOLCANO_RISE`, 7 m at the vent), thins its soil to one block and leaves bare basalt in ragged tongues round the vent; `GenPlacement._volcanic_stones` lays basalt cobbles and obsidian lumps on it.
  Breaking basalt or obsidian gives rubble (`basalt_rubble`, `obsidian_rubble`) and sometimes a knapping stone of it; both have half blocks for the half-metre steps.
  Soil traits (Block, question 54): every column has hardness, nutrients, moisture, drainage and a quality from `Soil.traits` (`data/soil.json`, the generator's `VoxelWorld.soil_at`)..
