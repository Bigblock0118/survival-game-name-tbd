# Season look: autumn colour and winter (current design)

Part of "Current design" in `CLAUDE.md`, in its own file so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- Winter look (Block, question 202; first draft): `SeasonLook` (`scripts/world/season_look.gd`, `data/climate.json` "season_look") works out the shader global `season_look` from the clock and latitude (x autumn turn, y bare at the start of spring until `leaf_out`, z grass dried to straw; zero in a fixed climate), set by `WeatherView` once a second.
  `scripts/world/season.gdshaderinc` has the shared functions: `blocks.gdshader` and `grass_sway.gdshaderinc` dry green toward straw, and deciduous leaves (`deciduous` species in the data with a `code`, autumn colour and `turn` shares) turn colour and drop by a per-leaf hash: pack trees by the `leafy` uniform on surfaces whose albedo path holds `_leaf` (`EntityViews._faded_tree_mesh`), far views by the impostor's greenness mask (`tree_impostor.gdshader`), built crowns by `INSTANCE_CUSTOM.a` = minus the code (`TreeModels.build`) with the colours in `entity_textured.gdshader`'s table (keep it in step with the data; the smoke test checks).
  Plants with a `dormant` stage (stage threshold 99, so the fixed-climate cycle never reaches it; shown by its `months`) show winter sprites; `dormant_gives` replaces `gives` then (`Gathering.plant_gives(e, hours)`; Block, question 411).
  New entity PNGs must be imported as Image like their neighbours, or `BlockTextures` skips them.

