# Shelters, rooms, cellars and smokehouses (current design)

Part of "Current design" in `CLAUDE.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- The HUD shows the structure class where you stand and Tab has a Surroundings panel (in a row across the whole inventory panel, beside Current goals; weather, temperature, day, season, region, biome, structure status and what the next tier, a cellar or a smokehouse needs; Block's "Player feedback").
  `Shelters.evaluate` (M5 PR 2, first draft) flood-fills the room around the player through blocks that don't seal (at most 24 across, 12 high; open sky stops it and each gap to the sky is an opening) and gives Block's classes: open air, covered, partial (3+ walls), shelter (a closed room, at most 3 openings), solid shelter (insulation at least `solid_min`).
  A gap of up to 2 open blocks is one opening, bigger gaps one per 2 blocks (Block, question 81).
  Insulation is the mean `insulation` of the walling and roofing blocks in `data/blocks.json`, placed pieces scaled by quality and green wood; a wall two blocks thick adds `thick_share` of the outer block's (Block, question 90).
  Warmth goes through `warmth_sources["shelter"]` (numbers in `data/survival.json` "shelter"; fires inside a closed room add more; `Shelters.step` warms the room over game time, kept in `players[pid].room_heat_c`).
  The result is cached until a block changes (`VoxelWorld.edit_count`).
  Cellars and smokehouses (M5 PR 5, first draft; Block's criteria) are closed rooms that meet extra criteria, with no special block: `Cellars.check` (floor 5+ below the ground around, no open gaps or windows, at most 3 doorways, a double door counting as one (`Shelters._note_piece`; Block, 2026-12-21, question 1280); food in placed storage inside is pulled toward `earth_c` at the cellar's latitude, so cellars far north are colder, `Storage.step`) and `Smokehouses.check` (a room 4 to 12 across with a firebox holding a fire joined by one 1-block opening and a `chimney` block on the far side; racks inside smoke from the firebox, faster by the setup, through `Smokehouses.smoke_at` in `DryingRacks.dry_food`).
  Store rooms (asked for by Kyle, 2026-12-24; first draft, `StoreRooms`): any closed room with no open gaps and no fire or embers inside that isn't a cellar.
  Food in placed storage inside keeps at the air pulled toward the day's mean by `even_share` times the room's insulation (nothing in a fixed climate, like `Shelters.even_c`), and with its floor sunk below the ground around (`Cellars.check`'s depth) toward the deep ground's temperature by `sunk_share` of a cellar's share, times the depth over the cellar's `depth_m` (`StoreRooms.keep_c`, from `Storage.keep_place` and `keep_air_c`, so milk in a store sours slower too).
  Raiders get into a store room or a cellar `raid_mult` as often (`StoreRooms.raid_mult` in `Raiders.hour_chance`).
  One flood answers for every block of the room, cached until a block changes (`StoreRooms.room_info`); the fire check runs each time.
  The storage target box says how cool it keeps now (`StoreRooms.storage_line`) and the Surroundings panel says whether the room is a store room or what it needs (`StoreRooms.status_text`).
  Open questions 4300 to 4305 (`docs/questions/q4300-store-rooms.md`).
  Cordage right-clicked on a beam or ridge cap hangs a cord (a rack entity with `hung` and its `beam` block), which falls when its beam goes (`Smokehouses.settle_cord`).
  A fire burning in a closed room with no chimney fills it with smoke (Block, question 107): `Smokehouses.indoor_smoke` (from `Shelters.step`) costs health and sets `players[pid].smoky` for the HUD's "Smoky" badge.
  Numbers in `data/survival.json` "shelter" "cellar", "store_room" and "smokehouse".
