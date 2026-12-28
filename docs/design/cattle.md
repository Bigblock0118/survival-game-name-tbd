# Cattle from aurochs (`Cattle`)

This is how the game works right now: an early draft that may change.
When a branch changes this system, it updates this file in the same pull request.

Block chose cattle as the first animals that carry and pull (2026-12-28, on a card: "Cattle first"), and tamed over generations from aurochs (question 333).
This page is the herd: how it eats, breeds and grows tamer.
Leading them and what an ox pulls is in [draft animals](draft-animals.md).

- **Keeping them.** An aurochs calf is grabbed with E like other young ones (`docs/design/husbandry.md`), and grown aurochs are driven into closed pens and two-armed pits like goats and sheep (Block, question 1323 (c); `docs/design/herding.md`).
  A pit takes one only in the wildwood (`Traps.lives_here` reads the species' `biome`).
- **Food and room.** `husbandry.eats.aurochs`; a portion fills one `portion_mult` as much as a goat, so it eats about twice as much, and the pen needs `space_per` cells for each before they breed.
- **Hand feeding, passed to calves** (Block, question 106401 (a), 2026-12-28).
- **Two numbers on the entity,** both 0 to 1: `bred`, what it was born with (missing means 0, from the wild), and `tame`, how used to people it is now.
  Food given by hand adds `tame_per_fed` times the share of a full belly it took in (times `young_mult` for a calf), never past `bred` + `reach` (`Cattle.on_fed`).
  A calf born in a pen starts, both numbers, at the mean of its mother's `tame` and the tamest fed mate's (`Cattle.on_born`, from `Husbandry._breed`).
  With the first numbers a herd fed by hand goes 0 to 35%, then 35 to 70%, then 70 to 100%.
- **Cattle.** One born with at least `cattle_bred` is cattle: `Husbandry.name_of` calls it Cow or Calf instead of Aurochs.
  It is still the species `aurochs` in the data.
- **Its look** (`CattleModels`, built from `AnimalModels.build`): smaller and squarer than an aurochs, with short horns, in one of four coats (red, black and white, dun, brown and white).
  The coat is the field `coat` (`Cattle.coat_of`), which a calf takes from one of its parents.
  All coats are one pale texture, `surface.coat_cattle`, tinted.
  A wild aurochs calf is drawn as the red calf.
  `AnimalModels.look_key` names what a live animal's model depends on: when it changes (grown up, gear put on), `EntityViews` builds the model again, and `AnimalFar` shares one far mesh per value.
- **What tameness does now:** a cow lets herself be milked from `milk_tame` (`Cattle.stands_for_milking`); she gives more than a goat (`milk.l_per_day`, and `max_l_of` for how much waits).
- An animal that runs off keeps `bred`, and starts from it when it is caught again; a carried calf keeps both.
- Saves and co-op: both numbers are plain fields on the animal, so there is no save version change and no new `request_*`.
- Numbers: `data/animals.json` "husbandry" "cattle".
  Open: `docs/questions/q106400-cattle.md`.
