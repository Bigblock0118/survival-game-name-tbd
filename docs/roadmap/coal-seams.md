# Coal seams

Asked for by Block (2026-12-28), one of three things he picked to work on next: "Coal seams: the game has no coal yet."
Block's answer to question 288 (2026-12-18) already put coal with iron ("each with its own system: ... coal with iron"), and Kyle's suggestion list (`kyle-next-suggestions.md`) held coal back until Block's iron work landed; the bloomery and the forge are now on main, so coal is built now.
Started 2026-12-28 on branch `claude/project-thread-ne6qnl` (draft pull request 1006); nothing is built until Block answers its questions.

## What is there today

- `Geology` lays granite, then sandstone, shale (slate in its belts, with the ironstone bed) and limestone (chalk in its belts); copper ore lies near faults and at the sandstone-shale contact.
- The only mineral fuel is none: fires burn wood, peat turf, driftwood and charcoal (`data/fire.json` `fuel`); charcoal is hottest (`materials.json` heat value 115) and is what the crucible, the bowl and shaft furnaces, the bloomery and the forge are built around (`Smelting.cfg()["charcoal_c"]`, the reducing charcoal bed).
- Peat lies in the fens and the moors (`Fens`, `Geology.moor`).

## Scope

- Coal as a rock: seams of black coal laid in the beds, a block or two thick, so a hillside or stream cut shows a black stripe.
- A coal item broken from the seam, and its place among the fuels.
- Art (block, broken and half forms, item icon, ground model) shown to Block as a preview before it goes in, a field guide page, smoke tests.
- Not here: coke and coal in smelting iron at scale (industrial age, `later-ages.md`), mine shafts and timbering (M8 mines), coal gas and tar.

## Open questions

Questions 100601 to 100603 in `docs/questions/q100600-coal-seams.md` (where coal lies, how it is found and dug, what it is for), asked on cards 2026-12-28.
