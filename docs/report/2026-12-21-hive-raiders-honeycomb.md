# Hive raiders, sting protection and honeycomb (2026-12-21)

Asked for by Block (2026-12-21: "hive raiders and sting protection; Kyle's honeycomb plans").
Block chose the badger and the brown bear as raiders, and every recommended answer of Kyle's questions 1040 to 1045.
Branch `claude/project-thread-777p0v`.

## What was built

- **Badger and brown bear** (`data/animals.json`): new species with box models in the reference style (`AnimalModels._badger`, `_bear`), coats, sounds borrowed from the boar and fox for now (question 1333), carcasses, and pelt chains (pelt, scraped, brain-tanned, fur, rawhide) with recipes, icons and ground models.
  The bear is about on some days only (`day_chance`), not before day 4 and never in winter (`Animals.night_on_day`), and charges like the boar.
  A bear fur makes a fur cloak; a badger fur a hat or mitts.
- **Hive raiders** (`HiveRaiders`): hourly rolls on kept hives with nobody near, and live raiders walking to hives (`WalkIns` kind "hive").
  Raids take combs, eat the brood with the last of them, and tip kept hives over (no comb until E sets them upright); a badger can't reach a raised hive, a bear reaches anything and tears wild nests open.
- **Stings** (`Stings`): worn clothing's `sting_guard` (up to 80%), and a green-grass smudge fire near a nest calms the bees like an ember.
- **Kyle's honeycomb plan** (`BeeNests`, `BeeNestViews`): the nest entrance set into the trunk with bees about it (bee oaks now drawn as pack oaks); an axe or adze cuts the hollow open and shows its combs; brood comb after the honey; a kept hive's cap lifted with E; felled bee trees keep their broken hollow on the log; crushed comb drains into liquid honey (`honey`, `comb_honey` liquids).
- Art: `tools/items/bee_raider_art.py` writes the coats, pelt icons, the honeycomb and brood comb models and icons, and `assets/models/voxel_items_more.json` (box models merged over `voxel_items.json`, one entry a line).
- Field guide: the "Bees and honey" page rewritten, a new "Hive raiders" page, sources for the new items.

## Changed on purpose

- E on a wild bee tree no longer takes comb straight away: the hollow has to be cut open first (question 1041).
- E on a kept hive lifts its cap first (question 1044).
- The old smoke checks for wild bees and kept hives were updated for both, and for the brood comb left after the last honey comb.

## Tests

- New step `smoke_bee_nests` (`tests/smoke_bee_nests.gd`).
- No save version bump: every new key is optional and old saves load as before (bee trees start closed, hives upright).

## Open

Questions 1330 to 1336 (`docs/questions/q1330-hive-raiders.md`).
