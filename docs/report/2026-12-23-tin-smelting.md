# Tin smelting in the shaft furnace (2026-12-23)

Asked for by Kyle (2026-12-23, restarting parked work); built to Block's design draft in `docs/roadmap/biomes.md`, "Tin smelting" (questions 2512 (b), 2515 (b), 2516 (a)).
First draft on branch `claude/project-thread-mwwjjb`, built on the granite moor's branch (pull request 535), which adds `tin_sand`, `tin_stone` and washing in the pan.

- Washed tin stone goes into a shaft furnace with the charcoal like copper ore and smelts down with the bellows through the tuyere.
- Each stone gives 0.1 kg of tin, so five stones (ten handfuls of black tin sand) make one 0.5 kg tin ingot (`tin_cake`, material `tin`); first draft numbers in `data/metal.json`.
- A shaft holds one metal at a time: once tin is in it, copper ore is refused until the tin ingots are broken out, and the other way round.
- The crucible refuses tin stone, black tin sand and tin ingots with a line saying why; tin ingots wait for bronze.
- New art: the tin ingot icon and ground model, the copper ingot's in tin grey (the ground model was added by hand to `assets/models/voxel_items.json`, whose generator is in Block's art folder).
- Field guide: a "Tin" paragraph on the smelting page and a "how to get" line for the tin ingot.
- Tests: `tests/smoke_tin_smelting.gd` (step `smoke_tin_smelting`).
- No save version change: a shaft saved before this has no `metal` key and is read as copper.
