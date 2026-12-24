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
  Round each player within `coast_near_m` of the shore, a square `player_reach_m` each way is walked a little each frame (`budget_us` from `FrameBudget`) whenever the surge's level changes by a 0.5 m cell or the player moves 8 m.
  On the shore out to `land_reach_m` inland, the cells from the sea's generated top up to surge plus tide are water wherever they are air (`set_cells`); out at sea the cells over its top are water up to the surge (the shader lowers the sea's columns by the tide as before), fewer further out, none `sea_taper_m` out.
  A river or pond standing above the sea's level is left alone.
  The cells are quiet edits that keep each chunk's `modified` (`_put`, as `Trails.lay_generated`), so water flow, dams and regrowth don't wake, and a chunk no one changed comes back from the generator without the flood.
  The chunk columns it laid water in are kept (`GameAuthority.surge` "laid", not saved) and drained a little each frame once no player's surge covers them (`_drain_some`), so the water goes when the storm passes or the player moves on.
  The water above the sea's generated top along the shore is the surge's, so a walk at a lower level drains it from a changed chunk after a load too.
- **What it wrecks** (`wreck`, after each walk that found water): a fire under the flood goes out (`put_out`, as the rain puts one out; a wild fire through `FireSpread.put_out`); a loose thing on the ground under it washes off, `wash_keep` of them (by id) thrown up on the first dry ground landward within `wrack_search_m` (`wrack_spot`), the rest lost to the sea.
  Placed pieces, racks and storage stand (question 4812: knocking light pieces down is not built).
- **The warning** (`_warn`): a player within `warn_near_m` of the shore is told "The sea is rising with the storm..." when the sea will stand `warn_m` over high tide in `warn_ahead_h` (1 game hour) and doesn't yet, at most once in `warn_again_h`.
- Swimming, wading, wetness, the cold water and breath read the flood's water like any water.
- Limits of the first draft: a hollow behind higher ground near the shore floods as if the sea reached it (question 4813); the surge doesn't run up river mouths; water laid in a changed chunk far from every player when the game is saved stays there until a player's walk passes over it at a lower level.
- No save change. Tests: `tests/smoke_storm_surge.gd`. Field guide: "The sea".
