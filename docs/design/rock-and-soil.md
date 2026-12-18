# Rock and soil traits (current design)

Part of "Current design" in `CLAUDE.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- Rock (world generation phase 2, first draft; Block, questions 36 and 162): `Geology` gives granite, then beds of sandstone, shale and limestone with chert, folded and broken by one fault per 512 m region (kept inside it), with copper ore (malachite) along faults and at the sandstone-shale contact; static and stateless, so workers call it (`Geology.noises` per thread, `Geology.ids` looked up once).
  Soil traits (Block, question 54): every column has hardness, nutrients, moisture, drainage and a quality from `Soil.traits` (`data/soil.json`, the generator's `VoxelWorld.soil_at`)..
