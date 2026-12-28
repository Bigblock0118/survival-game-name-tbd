# Storm surges (current design)

Asked for by Kyle (2026-12-24): "storm surges that flood low shores and wreck camps built too close".
First draft on branch `claude/storm-surges-1798106472` (pull request 790), built to the recommended answers of questions 4810 to 4812 (`docs/questions/q4810-storm-surges.md`), which stay open until Kyle answers them.
When a branch changes this system, it updates this file in the same pull request.

- **How high** (`StormSurge.surge_m`; `data/climate.json` "surge").
  Over the last `build_h` (6) game hours, the wind's strength above `from_wind`, scaled to 0 to 1 and squared, counts in full when it blows onshore (along `StormSurge.landward`, up the distance to the shore) and `pressure_share` of it whatever its direction; the mean of those times `max_m` (2 m) is the surge over the generated sea level, which is high tide.
  A full onshore gale gives 2 m, a thunderstorm's wind about 0.7 m, the same gale blowing out to sea 0.5 m.
  The tide comes off it (`level_m`: surge plus `Sea.tide_m`), so it floods most on a spring high tide.
  It comes from the clock and the seed alone, like the wind; none in a fixed climate (tests force one with `StormSurge.force`).
- **The flood** (`StormSurge.step`, from the host's `GameAuthority.tick`, timed as "tick: storm surge").
  Round each player within `coast_near_m` of the shore, a square `player_reach_m` each way is walked a little each frame (`budget_us` from `FrameBudget`) whenever the whole metre of water it needs changes or the player moves 8 m.
  Each walk has three parts (`_walk_some`): the sea's columns in the square get cells over their top; then the flood spreads out from them over the land column by column, out to `land_reach_m` inland, only while the land lies under the water, so a hollow behind a higher beach stays dry (question 4813); then the land it didn't reach is dried.
  The cells from the sea's generated top up to surge plus tide, rounded up to a whole metre, are water wherever they are air (`set_cells`), at sea and on land alike.
- **Its surface** (`lift_m`, `ease_spot`; Kyle, 2026-12-26: "broken water").
  The cells only hold the water: its surface is drawn and swum at the surge's own height, whatever the cells' top.
  Round each player the sea is lifted over the tide by what the surge asks for, whole out to 24 m and fading to none at 64 m (`fade_m`), inside the square the cells are laid in, so the raised sea slopes back down to the tide and never ends in a wall.
  A player more than half of `sea_taper_m` off the coast gets less of it, and none at `sea_taper_m`.
  The lift moves as slowly as the tide does (`Sea.eased`), rises only over water already laid (`_laid_m`) and the cells stay until it is down again.
  It is kept in `VoxelWorld.surge_spots`; `Sea.surface_shift` adds it for swimming, breath, canoes, aiming and sea animals, and `StormSurge.show` hands it to the water shader (`surge_m`, `surge_at`, `surge_fade`); a co-op client works out its own.
  The mesher marks the surge's water in the vertex colour's green (`ChunkMesher._mark_surge`, from `StormSurge.mesh_input`) and doesn't count its cells' edge out at sea as a bank; the shader draws no sides on it.
  While no surge is up or draining (`up`), water over the sea's level on the shore is somebody's own pool and is drawn and swum at its own top.
  A surge is up while any player's lift is, and for as long as any water the host laid is still in the world (`VoxelWorld.surge_laid`): a player who flew on, out past where the surge lifts anything, left squares of water behind that were drawn at their own tops again, as straight walls (Kyle, 2026-12-26; first draft on main (pull request 994)).
- **The water it lays.** The water look's flow map runs inland over the dry shore the surge can reach (`ChunkRenderer._flow_column`, `flow_mps`), so the flood's water moves and never draws as ice; the first pictures showed it frozen white in a cold spring.
  A river or pond standing above the sea's level is left alone.
  The cells are quiet edits that keep each chunk's `modified` (`_put`, as `Trails.lay_generated`), so water flow, dams and regrowth don't wake, and a chunk no one changed comes back from the generator without the flood.
  The chunk columns it laid water in are kept (`GameAuthority.surge` "laid", not saved) and drained a little each frame once no player's surge covers them (`_drain_some`), so the water goes when the storm passes or the player moves on.
  The drain goes first each frame, with a third of the surge's time (`DRAIN_SHARE`), then the walks, then the drain again with what is left: a player on the move starts a new walk every 8 m, and a drain that waited for the walks never ran behind them (pull request 994).
  A walk cut short by the player moving starts the next one from its first part.
  The water above the sea's generated top along the shore is the surge's, so a walk at a lower level drains it from a changed chunk after a load too.
  A walk with no surge to lay only takes water away, so it looks only at chunk columns where its water can stand (`_may_hold`): those the host laid some in (`surge` "laid") and those with a changed chunk at the surge's height, which a save brings back with the flood in them; a chunk no one changed is made from the generator, without it.
  Before that a player travelling along a coast in fair weather had the whole square read cell by cell again each 8 m, the surge's whole budget of every frame (1.5 ms a frame in Kyle's F10 run at sea, 2026-12-28; pull request 1116).
- **What it wrecks** (`wreck`, after each walk that found water): a fire under the flood goes out (`put_out`, as the rain puts one out; a wild fire through `FireSpread.put_out`); a loose thing on the ground under it washes off, `wash_keep` of them (by id) thrown up on the first dry ground landward within `wrack_search_m` (`wrack_spot`), the rest lost to the sea.
  Placed pieces, racks and storage stand (question 4812: knocking light pieces down is not built).
- **The warning** (`_warn`): a player within `warn_near_m` of the shore is told "The sea is rising with the storm..." when the sea will stand `warn_m` over high tide in `warn_ahead_h` (1 game hour) and doesn't yet, at most once in `warn_again_h`.
- Swimming, wading, wetness, the cold water and breath read the flood's water like any water.
- A walk costs about 3 s of one core here for the full square (most of it the distance to the shore per column), spread at `budget_us` a frame, so it takes about half a minute of play to finish; it starts again only when the level moves by a cell or the player by 8 m.
- Limits of the first draft: a pool somebody made on the shore is taken for the surge's while one is up; in co-op the sea round another player is drawn at the tide's height from far off; the surge doesn't run up river mouths; water laid in a changed chunk far from every player when the game is saved stays there until a player's walk passes over it at a lower level.
- No save change. Tests: `tests/smoke_storm_surge.gd`. Field guide: "The sea".
