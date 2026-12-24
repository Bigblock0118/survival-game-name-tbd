# Stone Age playtest: cold advice, name repeats, HUD overlaps (2026-12-24)

Built from vault tasks T-0134 to T-0136 (Block's work; moved from Copilot to Claude Code when Copilot ran out of usage), findings 2, 3, 5, 24, 28 and 29 of the Stone Age playtest on Block's PC.
No rates, thresholds or save data change, so the save version stays.

- The cold warning names what is making you cold (`PlayerSurvival.cold_causes`, `cold_tip`): standing in water, wet clothes, wind chill, cold air, nothing warmer on than the starting clothes, no fire near.
  A dry player on land is no longer told to get out of water; the action stays "Warm up".
- The target box no longer reads "Tall grass on ?": half-height grass blocks read as subdivided, and about half the stands in the test world stand on one (`VoxelHints.ground_name`).
- Item labels leave out a state or animal word the name already says, and a name's "(fresh)" gives way to the spoil tag: "Hare pelt (fresh, 24 h)" instead of "Hare pelt (fresh) (fresh hare) (fresh, 24 h)", for every pelt and hide.
- While asleep the target box is hidden, so it doesn't cover the sleeping text.
- The F3 tide line shows only within 64 m of the sea's shore (`Sea.NEAR_SEA_M`).
- With F3 on, the tips box moves below the overlay (`HUD.perf_bottom`).

Tests: new step `smoke_stone_age_fixes` (`tests/smoke_stone_age_fixes.gd`).
