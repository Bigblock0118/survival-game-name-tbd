# 2026-12-24: weir hurdles on oak and alder stakes wear more slowly

Built Block's answer (a) to question 3434: alder and oak stakes and weirs wear more slowly in water.

- A placed pen hurdle already keeps its whole stack in its block's data, so the wood of its stakes (the "haft" part, labelled Stakes) is known without a save change: `Weirs.stake_wood`.
- `Weirs.wear_per_hour` is times `Weirs.wood_mult`, from `wood_mult` in `data/animals.json` "weirs" "upkeep" (oak and alder 0.5, other woods 1); `GameData` checks every key is a wood and every number is above 0 and at most 1 (`Weirs.validate`).
- The target line of such a hurdle adds "Its oak stakes keep in water, so it wears slowly."; the field guide's weir upkeep paragraph says oak and alder stakes wear more slowly.
- No save version change: hurdles set before keep the wood they were made with (hazel unless made otherwise).
- Alder poles have no source yet (question 5101); the half rate is a first draft number (question 5100).
- Smoke step `smoke_weir_wood`: pine, oak and alder hurdles in the same current, the target line, an oak hurdle still standing when a pine one would have washed out, and a kept stack with no parts wearing as other wood.
