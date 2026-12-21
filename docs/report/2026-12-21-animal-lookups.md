# Animal lookups from one shared list (2026-12-21)

Item 10 of the efficiency audit (`docs/report/2026-12-21-efficiency-audit.md`); Block asked for every remaining item to be worked on (2026-12-21).
Branch `claude/animal-lookups`.

## What changed

- `EntityManager.typed_shared(type)`: the list `typed(type)` gives, kept until an entity of that type is added, removed or changes type (`type_version`, from the power network cache), and dropped by `replace_all`.
  Callers only read it; a list being read keeps its entities even if one is removed meanwhile.
- The animal scans use it: spawning and despawning (`Animals`), every animal's step (`Animals.step_all`), herd members, leaders, wolf pack turns and circling, alarms (`AnimalGroups`), breeding in a pen (`Husbandry._breed`), driving into a pen (`Herding`) and thrown weapons (`Hunting._fly`).
  Wolf pack turns asked for every animal twice per hunting wolf per frame, each time sorting and copying them all.
- Not changed: the co-op animal sync (`NetSync`), which the co-op traffic thread is reworking.

## Numbers

One call, 5,000 other entities: `typed("animal")` 12 µs with 60 animals and 64 µs with 300; `typed_shared` 0.5 µs either way.
Small today (tens of microseconds a frame with a hunting pack), growing with the herd sizes husbandry depth plans.

## Tests

New step `smoke_typed_shared` (`tests/smoke_typed_shared.gd`); the animal, herding, husbandry and pen steps pass unchanged.
