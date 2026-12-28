# F6 crab button (2026-12-28)

Kyle couldn't find crabs while testing PR 1044's numbers; his screenshot was in fresh water, where none live.
A headless run of the F6 sea jump on the test seed found crabs do come: the first after a few minutes, up to 4.

- F6, Player page, Sea row: "A crab near me (in the sea)" puts an edible crab on the sea bed within 60 m (`Animals.debug_spawn_near`).
- Co-op: `debug_spawn_crab` is in `ReplicaAuthority.FORWARDED`.
- Checks: `smoke_sea_animals`, 71 passed, 0 failed. No save change.
