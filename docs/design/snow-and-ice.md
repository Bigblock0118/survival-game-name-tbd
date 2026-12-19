# Lying snow and ice (current design)

Part of "Current design" in `CLAUDE.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- Lying snow and ice (Block, question 200; first draft): `Snow` and `Ice` (`data/climate.json` "winter") step snow depth and still-water ice hour by hour since the last midsummer per whole degree of latitude (an Engine-metadata series, run forward only; nothing saved).
  `SnowView` runs the series of the latitudes a degree either side of the player a day's hours a frame (`Snow.warm_near`), so walking into the next degree doesn't run its whole series since midsummer in one frame (about 100 ms; the stutter pass, 2026-12-19); the values are the same.
  `Snow.lying_cm(world, pos, hours)` is 0 under cover; `Snow.walk_mult` is in `speed_factor`.
  `Ice.thick_cm` thins ice by the current (`open_mps`); from `walk_cm` the top water cell blocks movement: `VoxelWorld.cell_blocks_box` asks `Ice.holds` while `world.ice_hours` >= 0 (set each frame by `Ice.refresh` from main and `GameAuthority.tick`).
  Drinking and filling through ice need a carried tool (`Ice.fill_refuse`); water traps frozen in catch nothing and lose quality when taken up (`Ice.trap_frozen`, `trap_wear`; question 126); `Haulers.ground_at` gives "snow", "ice" and "frozen" (question 150; a hauler's mult is capped at 1).
  `SnowView` (main, client side) builds a cover-height map round the camera while snow lies (a little each frame; moving on with nothing edited keeps the part still in the window), for the block shader's snow (`snow_cm`, `cover`) and the water shader's ice (`ice_cm`).
  **Tests run in a fixed climate** (`Climate.set_fixed(true)` in the smoke test's setup: the first day's early-spring curve from survival.json `night_min_c`/`day_max_c`, no weather, the old plant cycle); `tests/smoke_weather.gd` switches seasons on.
  A test that needs seasons turns them on and back off.
