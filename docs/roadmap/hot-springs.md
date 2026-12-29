# Hot springs and steaming ground

Asked for by Block (2026-12-27, "these are good additions we can start on now as well"), the third of six additions from the missing blocks and terrain report: hot springs in the volcanic fields, a landmark you can see from far off and a warm place to recover in winter.
The idea came from `docs/roadmap/biomes.md` ("Small features that could come with any biome").
Kyle had no work on it when this was started (no branch or pull request, 2026-12-27).
Status: first draft on main (pull request 983), see the design file; the pool is for soaking only, its water can't be drunk or carried (question 98303, decided by Block, 2026-12-29).

## Plan

- **Where.** Every volcanic field (`Geology.vent_of`, one region in three, exactly one in the first map away from the start) has a hot spring group on its flank, so one is found by walking to the old volcano (decided by Block's go-ahead on the list; the exact count and spots are this draft's own choice, questions below).
  The group is one warm pool and a few steam vents.
- **The pool.** A small pond (radius 2.5 to 4.0 m, a few blocks deep so you can sit in it) carved by the generator like the salt spring's, its water hot at about 38 to 42 degrees all year.
  A ring of pale `sinter` crust (silica laid down by the water) runs round it, so it can be told from far off.
- **Steaming ground.** Two to four vents (fumaroles) on the field's slopes: a small patch of yellow `sulphur_crust` ground with steam rising from it.
  Standing on a vent burns (a steady harm, like a fire, decided by Block, question 98301 (a)), so a careful player walks round the yellow; the pool itself is safe.
- **Seen from a distance.** A plume of steam over the pool and over each vent, visible from far off (like the band camps' smoke), thicker in cold air because steam condenses, so it is easiest to find on a winter's day.
- **Warm to recover in winter.** Standing or swimming in the pool warms your body instead of chilling it, up to normal: a winter refuge near a volcano.
  The pool never freezes and lying snow melts off the sinter ring.
  Leaving it wet in the cold chills you as always, so it is better to dry by a fire after.
- **Not for drinking.** Its water tastes of sulphur and minerals, so sips and water carriers refuse it (as brine), at first.
- **Sulphur.** No sulphur item yet: the crust only marks the vents (decided by Block, question 98302 (a)); a use such as strong tinder waits for the fire system.

## What is not in the first draft

- Bottling the hot water (warm water to carry, hot water for boiling), mud pots, geysers, bathing for wounds and warm-water fish.
- Hot springs outside volcanic fields (a second kind on a fault, Block's report says hot springs belong in the volcanic fields).

## Work list

- [x] Plan, questions and draft pull request.
- [x] Generation: pool, sinter ring, vents and sulphur patches (`HotSprings`).
- [x] Art: sinter and sulphur ground textures, a preview for Block before they go in.
- [x] Soaking warms (`Survival`, `ColdWater.water_c`), no ice or snow, no drinking.
- [x] Steam plumes (`SteamViews`).
- [x] Vents burn; no sulphur item yet (Block, 98302).
- [x] Guide page, tests, save version and generation golden.
