# The old tin camp (current design)

Decided by Block (2026-12-28, on cards: "Old tinners' camp you repair" and "A camp's elder tells you"; the sketch: "camp looks really good"); first draft on main (pull request 1075); the plan is in `docs/roadmap/tin-expedition.md` and the numbers are questions 107501 to 107503 (`docs/questions/q107500-tin-camp.md`).

- **The camp (`TinCamps`, `scripts/world/tin_camps.gd`; numbers, loot and texts in `data/discovery.json` "tin_camp"):** each granite dome gets one old tinners' camp beside one of its streams, if any place on it fits.
  - The hut: a mossy dry stone footing 7 by 6 blocks with a door gap, under a turf wall that is whole, slumped to half a block or gone from place to place; a cold hearth and an old heather bed inside, three fallen roof poles.
    Its floor is cut and filled level, and where the ground falls away the footing goes down to it.
    The walls take the sod roof and pole pieces that exist, so a mended hut counts as a shelter like any other.
  - The diggings: a hollow of bare gravel beside the hut with four heaps of washed stones, each with a skirt half a block high; a worn antler pick lies there.
    They never cut into the hut's own ground.
  - The trough stands in the stream, its floor a little under the water's surface, on posts down to the bed.
- **Placing:** `TinCamps.find_begin` and `find_some` look over the dome from a start the seed picks and stop once `pick_of` places on the heath with ground stepping a block at most have been found; the best is the one with the most tin in its stream, a place off the heath or on a slope counting for less.
  A stream's middle runs 2 blocks deep, so the trough is set by walking down the distance to water until the bed under its whole length is at most `max_depth` deep.
  A place needs flowing water, tin of at least `min_tin`, no tree close by, and room from the region's band camps, old work sites and ruins (`Ruins` and `SettlementSites` keep clear of it in turn).
  - The search takes 15 to 540 ms a dome in all, so `WorldGenerator.step_job` spreads it over frames; `place_region` does it whole when a region is made at once, and both give the same place.
  - Only the region that holds the dome's middle places it; no region of the first map does.
  - The blocks are laid as each chunk column fills (`TinCamps.stamp` from `VoxelWorld._finish_fill`), as `Ruins` does; the camp is in the world's meta (`TinCamps.sites_of`), not saved, and its trough, hearth, bed and loot are generated entities.
- **Finding it (`TinCamps.step`, on the host):** walking within `find_m` writes "tin_camp:found" in the journal once, says what is there, and marks every carried map that covers the place with the "old site" sign ("Old tin camp").
- **The trough (`TinTroughs`, `scripts/gameplay/tin_troughs.gd`, entity `tin_trough`; numbers in `data/metal.json` "tin_trough", laid over the sluice's):**
  - It is found choked: E digs out one of `silt` loads of gravel at a time, and `silt_tin` handfuls of black tin sand lie under the last.
  - Then each `plank` right-clicked onto it closes one of `gaps`; the last writes "tin_camp:mended".
  - Mended, it is worked by `Sluices` (`Sluices.cfg_of(e)` picks its numbers): it holds more, washes faster, loses less, and a load wears its stretch of bed out half as much (`bed_wear`).
  - Its posts are driven into the bed: it can't be taken up, and nothing put into it as planks comes back out, so it gives no free items.
- **The elder's word (`TinWord.hear`, `scripts/gameplay/tin_word.gd`, called from `Settlements.interact`; texts in "tin_camp" "word"):** pressing E by a band's elder, once you have poured a first casting (journal "casting") and the band's goodwill to you is at least `likes`, tells you the compass direction and the days of walking to the nearest granite moor (`walk_m_a_day`) and what to look for.
  It is said once a player, or not at all once they have found a camp, and is kept in the journal ("tin_word:WAY|DAYS|BAND").
  A caster the band doesn't know well hears that the elder won't say.
  Nothing is marked on a map and no arrow points there (question 750).
- **Co-op:** the camp comes from the seed on every machine; the trough is an entity and its work goes through the requests the sluice uses, so clients need nothing new; the word and the journal are the host's.
- **Checks:** `tests/smoke_tin_camp.gd` (a found step: data, the trough's digging, mending and washing, the elder's word; `in_world`, called from `tests/smoke_moor.gd`, checks a camp in a real dome: placed once, the same when the search is spread over frames, hut, floor, trough in moving water, finding it) and three looks at the trough in `tests/smoke_target_hints.gd`.
