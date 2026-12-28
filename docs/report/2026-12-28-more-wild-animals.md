# Eight more wild animals

Asked for by Kyle, 2026-12-28; pull request 1107, stacked on the small-voxel sea animals (branch `claude/project-thread-a2vcte`).

- Raven, adder, wolverine, pine marten, mountain hare, red squirrel, white-tailed eagle and pond turtle, each with a small-voxel model, a carcass and tracks where it leaves any.
- What each does, and where the code is: `docs/design/more-wild-animals.md`.
- New goods: wolverine, marten and squirrel furs and what is sewn from them, eagle feathers for arrows and darts, a turtle shell bowl.
- New field guide page "Ravens, eagles and other wild animals", and the raiders page names the wolverine.
- No save version change: old saves load, and the animals appear as new ones arrive.
- Changed on purpose: `Traps.lives_here` now checks an "any habitat" animal's biome too, so a mountain hare is trapped only in the north, and `tests/smoke_animal_look.gd` lets a snake have no legs.
- New checks: `tests/smoke_wild_animals.gd`.
- Not built: recordings of their own voices (question 110701).
