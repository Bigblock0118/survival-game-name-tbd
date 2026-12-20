# Young animals' carcasses stay small; organs keep their animal (2026-12-20)

Asked for by Kyle (2026-12-20): a baby boar he killed turned into a full-grown boar's carcass.
Branch `claude/project-thread-7dmk0i`.

## Cause

`Butchery.make` copied only the smaller `yield` from a young animal, not that it was young.
The carcass model, its pick box and the plain capsule fallback all sized it from the species alone, and `AnimalModels.build` turned the young look off for any carcass.

## What changed

- A young animal's carcass keeps `young: true` (`Butchery.make`), for every way an animal dies (hunting, wounds, traps, predators, a kept one starving).
- `AnimalModels.build` draws a carcass with the young look and scales it by `Husbandry.scale_of`, as the live animal is drawn; a skinned piglet loses its stripes, and a duckling or gosling lies on its side at its own size.
- `EntityManager.aabb_of` and the capsule fallback size a carcass with `Animals.size_of(e)`, so the pick box fits too.
- No save change: old carcasses have no `young` and stay as they are.

## Also: a boar's bladder was a deer's

Kyle (2026-12-20) gutted the boar and got a deer bladder.
The bladder and stomach items' only part defaults to deer hide, and butchery made them with the default.
`Butchery.hide_choices` now makes any hide part of what a carcass gives from that species' hide (`boar_hide`; both deer `deer_hide`), and the bladder flask and paunch bag carry it on.

## Tests

- Smoke `smoke_m5_husbandry`: a young boar's carcass is young, its size and pick box are under 0.6 of an adult's, and its model is drawn smaller; a boar's bladder is boar hide and a roe deer's deer hide.
- Smoke `smoke_voxel_look`: its old check that a carcass keeps the adult look now checks a young carcass has no tusks and an adult's has them.
