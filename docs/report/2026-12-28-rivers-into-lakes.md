# Rivers run into lakes at the lake's level (2026-12-28)

Kyle's report ("broken river", two pictures from test copy 17): far north in winter, a stepped, blurry wall ran through a lake.

- **Cause (on main, not a draft):** a lake's outflow came down to the next lake's level only at its very last point, which lies at 0.6 of that lake's radius from its middle.
  From the shore to there the river stood a block higher than the lake round it, and the wall was the side of its water.
  All 28 outflows in the survey of four seeds (Kyle's seed among them) did it, and 7 of about 2,000 other rivers did too.
- **Fix:** every river into a lake lies at the lake's level from 24 m before its shore (`Basins._lake_flat_index`), as rivers into the sea already did.
  The step down is now a small one in the river, before the lake.
- **Ice:** the river stayed open at -16 °C because its current kept its full speed out to its end in the lake.
  The current now dies away in the lake, so ice closes over it there; the river itself stays open in its middle as before (question 200).
- **Bed:** the shallow edges of the river's bed no longer stand up through the deeper lake.
- **Save version:** the land made from the seed changes at lakes, so the save version goes up by one and older worlds don't load.
- **Tests:** `tests/smoke_lake_inflow.gd`, which fails on main (14 of 14 outflows too high, 339 of 23,309 lake columns off its level).
  At Kyle's spot, 263 of the lake's 25,735 columns stood at 82 instead of 81 before, and none do now.
  Not looked at in the running game.
