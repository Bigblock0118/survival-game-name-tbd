# Kinds of forest (asked for by Kyle, 2026-12-28)

Part of the plan in `ROADMAP.md`.
The design as built is in `docs/design/woodlands.md`; its open questions are 109201 and 109202 (`docs/questions/q109200-kinds-of-forest.md`).

## Decided

- Forests of different woods, "like oak and the others", instead of one mix everywhere (Kyle, 2026-12-28).
- Realistic: each forest grows where it would in real life, by soil, wetness, height and climate, with some other trees mixed in and soft edges (Kyle, 2026-12-28: "keep it ralistike").
  This answers question 3440 with (c), each kind in its own stands.
- The first 1024 m map keeps its trees (Block, question 2502), edges blend over tens of metres (Block, question 2508), and the climate forests begin where Block put them (questions 4400, 91005 and 91007); their edges only swing further out from there.
- The tree models aren't changed here: that is Kyle's voxel trees (pull request 1085).

## Built

- First draft on branch `claude/project-thread-clbw3v` (pull request 1092); next step: the full tests, then the save version.
- Oak, birch, pine, spruce, ash and elm, and yew woods by the ground; spruce, pine, birch and larch woods in the taiga; beech woods and linden woods in the wildwood; alders along the water; a "Forest" line on the Surroundings panel; a guide page.
- Ash, maple and alder now grow near the start's edge, not only in the wildwood and the floodplains, so their wood comes earlier.

## Next

- Kyle saw the map and wants to try the patches at the size they are (2026-12-28); next is trying them in the game, in a test copy with a new world.
- Ground plants of their own for each wood (bluebells, bracken, bilberry under pines) are an idea, not planned.
