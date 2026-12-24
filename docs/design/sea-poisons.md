# Sea food that poisons you

Part 5 of Kyle's sea animals (asked for by Kyle, 2026-12-24: "can we add stuff you can eat in the ocean that is poison").
It hooks into the one food poisoning system (`FoodPoisoning`, `docs/design/mushrooms-and-poisoning.md`) instead of adding its own.
All of it is a first draft, and every number is a draft until a playtest.

## Shellfish in a bloom

- `SeaBlooms` (`scripts/gameplay/sea_blooms.gd`, settings in `data/survival.json` "sea_blooms").
- In late spring and summer (`months` [2, 5], the months without an R), each square of the coast (`square_m`, 384 m) blooms in a spell of `spell_days` (4) with chance `chance` (0.3).
  A bloom is a pure function of place and game hour: no state, nothing ticks, the same answer on every machine.
- A plant species with `blooms` (data/plants.json: sea mussel beds, oysters, queen scallops, soft-shell clams and whelks; not periwinkles or shore crabs, which don't filter the water) gives food stacks marked with the bloom's poison (`bloom`, a share from 0 to 1) when gathered where the coast is in a bloom (`Gathering._gather`).
- Nothing shows on the stack.
  Merged stacks average the share by count, like freshness (`Inventory._merge`), so a poisoned handful mixed into clean ones can't be told apart and is weaker a portion.
- Cooking, boiling and roasting keep it (`SeaBlooms.carry`, beside `Salting.carry` in `Spoilage` and `Oven`), and a pot entry with it poisons a stew (`Stews`, `SeaBlooms.stew_poison`).
- Eating a portion starts a `shellfish_toxin` course of `share × dose` (`SeaBlooms.after_eating`, from `PlayerSurvival.eat`): within half an hour the lips and fingers go numb, then a heavy weakness; no remedy settles it and charcoal has no say.
  One portion costs a few health; a dozen kills.

## Acid weed

- Desmarestia, a bushy olive-brown weed of the rocky reefs (`acid_weed` in data/plants.json, `where` `sea_reef`, rare), cut with E like kelp.
- Its item has a `poison` (`acid`): eaten, it burns the mouth and stomach for a few hours; a settling remedy ends it.
  `WildFoods.after_eating` starts the course of any item's `poison` that isn't a mushroom's (mushrooms keep their own path in `Mushrooms`).
- Art: `tools/items/acid_weed_art.py` (plant models merged into `assets/models/voxel_plants.json`, the cut weed into `assets/models/voxel_items_sea.json`, its icon); far sprites from `tools/plants/far_sprites.py acid_weed`.

## Not built yet

- Seal liver (too much vitamin A) waits for the seals of pull request 797.
- Raw shark meat: the only shark in the game is the basking shark, whose meat isn't poisonous; the poisonous one is the Greenland shark (question 5131).
- Mussel poles and oyster cultch from the shellfish farms (pull request 787) take up a bloom once both merge.
- Open questions 5130 to 5134 in `docs/questions/q5130-sea-poisons.md`.
