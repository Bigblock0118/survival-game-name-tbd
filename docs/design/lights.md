# Torches and lamps (current design)

Part of "Current design" in `CLAUDE.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- Lighting (M5 PR 6, first draft; Block, question 15): torches (rolled bark, pitch, tallow: 1 to 3 game hours; a dried mullein stalk, from the `mullein` wild plant at its seeding stage, dipped in fat or pitch) and the fat lamp are items with a `light` block in `data/items.json` (`Lights`).
  Their state is on the stack (`lit`, `burn_h` left when last lit or snuffed, `lit_at`), worked out from the clock.
  A torch lights at a burning fire or from a lit light, shines held in the hand or off-hand (`Lights.held_glow`, `LightViews` draws flame and light from a model's `flame_at` node), is snuffed with C (`request_snuff`) and relit, pushes into the ground as entity type `light`, lights laid tinder, and goes out under water (`Lights.douse`); burned-down torches go in the curing pass.
  A lamp set down is filled with fat (`fuel_h` each).
  An item that both places a cell and has recipes (clay, limestone rubble) is laid to craft only with Shift+RMB (target `lay`, `Workpieces.wants`).
  `Surroundings` reads the weather, date, month and sunrise from `Weather` and `Calendar`; the region is named by latitude.
