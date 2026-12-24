# The first fire no longer holds a frame (2026-12-24)

Found by Kyle's overnight bug hunt on main `b7704cca`.

- Flying past a band camp on seed 12345 held one frame for 250 to 270 ms.
  The band's people came out and their fire was lit (`Settlements.keep_fire`), and drawing that first burning fire made its campfire model, its flame flipbook and its smoke and spark pictures on the spot: about 60 ms of the frame here, and about 35 ms more for the first fire seen at all (the cold pit).
  The rest of that frame was new land and the people's own models.
- The four campfire models and the three fire pictures are now made behind the loading screen (`FireModels.prewarm`, from `EntityViews.prewarm_models`), as the other models are.
  The first fire a player lays or lights gets the same benefit.
- No design change, no save version change.

## Tests

- `tests/smoke_fire_art.gd`: the list of models made ahead is every model a fire stage picks, and making them leaves all of them ready.
- `tests/boot_test.gd`: after a real start, the campfire's models and pictures are ready. Without the fix that check fails.
