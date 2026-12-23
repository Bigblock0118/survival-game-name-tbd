# The beech and linden wildwood (started by Kyle, 2026-12-23)

Part of the plan in `ROADMAP.md`.
Number 5 on Block's ranked biome list (`docs/roadmap/biomes.md`, "Southern broadleaf wildwood: beech and lime").
Kyle asked to start it on 2026-12-23; Block has no branch for it.
Its open choices are questions 3110 to 3119 (`docs/questions/q3110-wildwood.md`).

## Decided

- Kyle builds the biomes (Block, 2026-12-23); beech and lime trees come together in one tree pass (Block, questions 1561 and 1756).
- It lies outside the first 1024 m map (Block, question 2502 (a)), follows latitude as a climate biome (question 2501 (a)), blends at its edge over tens of metres (question 2508 (a)) and brings only the animals it needs (question 2507 (a)).
- Scope of the first draft: beech and linden with their uses (nuts, bast cord); ash, maple, hornbeam, fruit trees and aurochs follow in later branches (Kyle's thread, 2026-12-23: the recommended scope, taken so the look could be shown first; Kyle can widen it).

## First draft on branch `claude/project-thread-dw8nhk` (not merged)

Built to each open question's recommended option; previews go to Kyle, then Block, before it is marked ready.

- **Trees:** beech and linden (the lime tree, question 3110) as built trees with their own bark, leaves, leaf cards and end grain, spring green, autumn colour (beech copper and holding its leaves late, linden clear yellow and bare early) and bare winter crowns.
  Beech 15 to 21 m with a clean grey bole and a tall dense dome; linden 14 to 19 m with arching limbs and shoots round its foot.
- **Where:** from about 4 degrees south of the start (question 3111), in place of the lowland wood's oak and birch; one tree in ten stays an oak, and the elms by water and the yews stay.
  The canopy is closed off the plains, with the trees standing further apart than oak and birch do.
- **Forest floor:** leaf litter ground (`forest_floor` block) under the closed canopy, with no tall grass and only woodland plants, breaking into grass toward clearings and the wildwood's edge.
- **Uses:** beech nuts lie under beeches (question 3115); a linden's bark strips into linden inner bark, which twists into the strongest inner-bark cord and rope; beech is a first-rate fuel and charcoal wood, linden a soft carving wood and a poor fuel.
- **Not built yet:** far views of the two trees beyond 60 m (baked after the shapes are approved), a field guide page, aurochs and wild cat (question 3112), ash, maple and hornbeam (3113), a spring carpet (3114), beech nut oil (3115), trails and regrowth on litter (3117), linden honey, pannage for kept pigs.

## Clashes to line up

- The sea (pull request 519), the granite moor (pull request 535) and the fen and bog also change world generation and `SaveSystem.VERSION`; whichever merges later takes the next number and writes `tests/golden/generation.txt` again.
- Blocks the generator writes must be among the first 64 block states (`BlockRegistry.IDENTITY_MAX`); 7 were free before this branch, which takes 2 (`forest_floor`, `forest_floor_half`).
  The moor's heath and peat and the fen's ground need theirs from the same 5 left.
