# Grass creeping back no longer reads land far away (2026-12-24)

Found by Kyle's overnight bug hunt on main `b7704cca`: a hitch of 40 to 180 ms four times a game day (every `check_hours` of plant spread), in "tick: curing, fire spread, trails".

- `PlantSpread.creep_grass` looked at every column on its watch list, wherever it was.
  Rock carvings cut when a new region is made are logged as edits, so their columns (and the ones beside them) joined the list; by the next check that far land was often dropped again, and reading it filled each column from the generator on the main thread, 4 to 20 ms apiece.
  It happened whenever regions were being made, so all the time while exploring.
- The check now skips a column whose land isn't filled and leaves it on the list for when it is filled again (`VoxelWorld.filled`), as the rule for work far from the player asks.
  What it does with filled land is unchanged.
- Not changed: carvings still log their blocks as edits; making them quiet edits (`VoxelWorld.quiet_edits`) would keep them off the list in the first place, which is a call for whoever owns carvings.
- No save version change.

## Tests

- New step `smoke_grass_creep_far` (`tests/smoke_grass_creep_far.gd`): with a watched column in land dropped as `unload_far` drops it, the check fills nothing and keeps the column on the list.
  Without the fix both checks fail.
- A game day at 40 times speed at the start of seed 12345: four frames of 160 to 240 ms before, none after.
