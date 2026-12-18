# Shelters, rooms, cellars and smokehouses (current design)

Part of "Current design" in `CLAUDE.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- The HUD shows the structure class where you stand and Tab has a Surroundings panel (in a row across the whole inventory panel, beside Current goals; weather, temperature, day, season, region, biome, structure status and what the next tier, a cellar or a smokehouse needs; Block's "Player feedback").
  `Shelters.evaluate` (M5 PR 2, first draft) flood-fills the room around the player through blocks that don't seal (at most 24 across, 12 high; open sky stops it and each gap to the sky is an opening) and gives Block's classes: open air, covered, partial (3+ walls), shelter (a closed room, at most 3 openings), solid shelter (insulation at least `solid_min`).
  A gap of up to 2 open blocks is one opening, bigger gaps one per 2 blocks (Block, question 81).
  Insulation is the mean `insulation` of the walling and roofing blocks in `data/blocks.json`, placed pieces scaled by quality and green wood; a wall two blocks thick adds `thick_share` of the outer block's (Block, question 90).
  Warmth goes through `warmth_sources["shelter"]` (numbers in `data/survival.json` "shelter"; fires inside a closed room add more; `Shelters.step` warms the room over game time, kept in `players[pid].room_heat_c`).
  The result is cached until a block changes (`VoxelWorld.edit_count`).
  Cellars and smokehouses (M5 PR 5, first draft; Block's criteria) are closed rooms that meet extra criteria, with no special block: `Cellars.check` (floor 5+ below the ground around, no open gaps or windows, at most 3 doors; food in placed storage inside is pulled toward `earth_c` at the cellar's latitude, so cellars far north are colder, `Storage.step`) and `Smokehouses.check` (a room 4 to 12 across with a firebox holding a fire joined by one 1-block opening and a `chimney` block on the far side; racks inside smoke from the firebox, faster by the setup, through `Smokehouses.smoke_at` in `DryingRacks.dry_food`).
  Cordage right-clicked on a beam or ridge cap hangs a cord (a rack entity with `hung` and its `beam` block), which falls when its beam goes (`Smokehouses.settle_cord`).
  A fire burning in a closed room with no chimney fills it with smoke (Block, question 107): `Smokehouses.indoor_smoke` (from `Shelters.step`) costs health and sets `players[pid].smoky` for the HUD's "Smoky" badge.
  Numbers in `data/survival.json` "shelter" "cellar" and "smokehouse".
