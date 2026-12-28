# Coal seams

Asked for by Block (2026-12-28), one of three things he picked to work on next: "Coal seams: the game has no coal yet."
Block's answer to question 288 (2026-12-18) already put coal with iron ("each with its own system: ... coal with iron"), and Kyle's suggestion list (`kyle-next-suggestions.md`) held coal back until Block's iron work landed; the bloomery and the forge are now on main, so coal is built now.
Started 2026-12-28 on branch `claude/project-thread-ne6qnl` (draft pull request 1006): Block answered questions 100601 to 100603 the same day and OK'd the art ("art is good", previews/coal/coal_coke_v1.png).
First draft built on the branch (report `docs/report/2026-12-28-coal.md`, design `docs/design/coal.md`); next: the full smoke shards, main's next save version and the generation golden, then ready.

## What is there today

- `Geology` lays granite, then sandstone, shale (slate in its belts, with the ironstone bed) and limestone (chalk in its belts); copper ore lies near faults and at the sandstone-shale contact.
- The only mineral fuel is none: fires burn wood, peat turf, driftwood and charcoal (`data/fire.json` `fuel`); charcoal is hottest (`materials.json` heat value 115) and is what the crucible, the bowl and shaft furnaces, the bloomery and the forge are built around (`Smelting.cfg()["charcoal_c"]`, the reducing charcoal bed).
- Peat lies in the fens and the moors (`Fens`, `Geology.moor`).

## Scope

- Coal as a rock: seams of black coal laid in the beds, a block or two thick, so a hillside or stream cut shows a black stripe.
- A coal item broken from the seam, and its place among the fuels.
- Art (block, broken and half forms, item icon, ground model) shown to Block as a preview before it goes in, a field guide page, smoke tests.
- Coke baked from coal in the kiln (Block, question 100603: "heat, smelting, forging, and coke").
- Not here: coke ovens and coal at industrial scale (industrial age, `later-ages.md`), mine shafts and timbering (M8 mines), coal gas and tar.

## Decided

- **Where coal lies** (Block, question 100601 (a)): coal basins 600 to 900 m across, about one every 2 to 3 km, two or three seams a block or two thick, one basin reaching into the first map.
- **Finding it** (Block, question 100602 (a)): seams broken with a pick or hammerstone, plus loose lumps over shallow seams and on a basin's stream banks.
- **What it is for** (Block, question 100603, in words): "heat, smelting, forging, and coke". How raw coal and coke differ is Claude's reading, open to Block or Kyle: raw coal works everywhere but smokes and costs smelted metal some quality; coke, baked in the kiln, is hotter and clean.

## Open questions

None open; questions 100601 to 100603 in `docs/questions/q100600-coal-seams.md` are answered.
