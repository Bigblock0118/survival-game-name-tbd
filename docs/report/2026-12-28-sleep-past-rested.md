# Sleep past rested (2026-12-28)

Block: "players should be able to sleep past 0h exhaustion".

- Reaching 0 h of exhaustion no longer wakes you: you stay asleep, time keeps running fast, and you get up with Z (`Survival.step`).
- You still wake by yourself when too cold, and now also when out of water or food (`zero_water_h` or `starving_h` above 0), so a long sleep cannot starve a player who walked away.
- The sleep screen says "Rested; sleep on or get up." at 0 h; the field guide's sleep page and `docs/design/survival.md` say the same.
- Checks: `tests/smoke_test.gd` (still asleep at 0 h three hours on; wakes when out of water) and the night-3 bot gets up when rested.
- No save format change.
