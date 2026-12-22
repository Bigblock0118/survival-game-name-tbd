# Target hints check: passes alone again (2026-12-22)

- `smoke_target_hints` failed when run alone on main (05c6d68): 8 looks with a hammerstone held read "(likely: rubbing stone)" where the golden file had "(likely: crude stone map)".
- Cause: the step kept the player's remembered craft choices from earlier steps. In its CI shard an earlier step chooses the crude stone map from a hammerstone, so the guess followed that choice; alone there is no choice yet, and since the rubbing stone recipe came in (PR 404, question 1488) the guess for a fresh player is the rubbing stone (the first ready recipe whose first step fits the held tool and that the player doesn't own yet).
  CI stayed green because it only runs the step in its shard.
- Fix (test only): the step clears `CraftChoices.LAST_KEY` for its looks and puts it back after, and the golden file was written again; only those 8 lines changed.
- No game code changed.
