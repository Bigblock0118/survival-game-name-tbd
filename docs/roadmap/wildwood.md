# The beech and linden wildwood (started by Kyle, 2026-12-23)

Part of the plan in `ROADMAP.md`.
Number 5 on Block's ranked biome list (`docs/roadmap/biomes.md`, "Southern broadleaf wildwood: beech and lime").
Kyle asked to start it on 2026-12-23; Block has no branch for it.
Its open choices are questions 3300 to 3309 (`docs/questions/q3300-wildwood.md`) and 3440 to 3449 (`docs/questions/q3440-wildwood-more.md`).

## Decided

- Kyle builds the biomes (Block, 2026-12-23); beech and lime trees come together in one tree pass (Block, questions 1561 and 1756).
- It lies outside the first 1024 m map (Block, question 2502 (a)), follows latitude as a climate biome (question 2501 (a)), blends at its edge over tens of metres (question 2508 (a)) and brings only the animals it needs (question 2507 (a)).
- Scope of the first draft: beech and linden with their uses (nuts, bast cord), the recommended scope, taken so the look could be shown first (Kyle's thread, 2026-12-23).
- Kyle saw the first draft's pictures and said "looks good" (2026-12-23).
- The rest is built now, in the same branch: ash, maple, hornbeam, the fruit trees and the aurochs (asked for by Kyle, 2026-12-23: "all of them" of the jobs put to him; questions 3302 and 3303).
  Block had decided the aurochs comes "later" (later wild animals, 2026-12-16) and that each biome brings only the animals it needs (question 2507); the aurochs lives only in the wildwood.

## First draft on main (pull request 554)

Built to each open question's recommended option.
Kyle saw the previews, played it in the test copy on his PC and had the leaf litter redrawn as a thin layer of leaves on dirt ("keep them", 2026-12-23).

- **Trees:** beech and linden (the lime tree, question 3300) as built trees with their own bark, leaves, leaf cards and end grain, spring green, autumn colour (beech copper and holding its leaves late, linden clear yellow and bare early) and bare winter crowns.
  Beech 15 to 21 m with a clean grey bole and a tall dense dome; linden 14 to 19 m with arching limbs and shoots round its foot.
- **Where:** from about 4 degrees south of the start (question 3301; with pull request 910's climate bands that is about 11,200 blocks south of it, in the middle band, Block, question 91005, where the latitude is now 7.6 degrees, question 91009), in place of the lowland wood's oak and birch; one tree in ten stays an oak, and the elms by water and the yews stay.
  The canopy is closed off the plains, with the trees standing further apart than oak and birch do.
- **Forest floor:** dirt under a thin layer of fallen leaves (`forest_floor` block; drawn as single leaves lying on the dirt, asked for by Kyle, 2026-12-23) under the closed canopy, with no tall grass and only woodland plants, breaking into grass toward clearings and the wildwood's edge.
- **Uses:** beech nuts lie under beeches (question 3305); a linden's bark strips into linden inner bark, which twists into the strongest inner-bark cord and rope; beech is a first-rate fuel and charcoal wood, linden a soft carving wood and a poor fuel.
- **The other trees (asked for by Kyle, 2026-12-23):** ash (16 to 22 m, a tall clean trunk and an open high crown, the first to drop its leaves), maple (12 to 17 m, a broad round dome, orange in autumn), hornbeam (9 to 14 m, a smaller tree under the others, holding its leaves late), each with its own bark, leaves, end grain, wood numbers and autumn colour.
  Their shares were question 3440, answered by Kyle on 2026-12-28 (`docs/roadmap/woodlands.md`).
- **Fruit trees (asked for by Kyle, 2026-12-23):** crab apple (5 to 8 m, low and wide) and wild cherry (10 to 15 m, red bark with pale bands, red in autumn) where the wildwood thins out at its edge and round its glades.
  Crab apples lie under their tree in autumn and keep for weeks; wild cherries in early and mid summer and are gone in a day or two.
  Both dry on the rack, stew in a pot (and go in one-pot stews), and grind into mash that strains or presses into juice fermenting into crab apple wine or cherry wine (decided by Block, question 3441 (b), 2026-12-24; first draft on main (pull request 721), item art approved by Block 2026-12-24; `docs/design/juicing.md`, questions 4100 to 4102).
  The fallen fruit's pictures are the acorns' recoloured, a first draft.
  Follow-ups answered by Block on 2026-12-24 on cards (question 4100 to 4102): keep the numbers until a playtest (as built); crab apple and cherry juice take honey for mead and the mash makes jam, by the berry rules (first draft on main (pull request 1016)); kept goats and sheep also eat apple pomace (first draft on main (pull request 1016)).
- **Aurochs (asked for by Kyle, 2026-12-23):** the wild ox, only in the wildwood (`biome` in `data/animals.json`), in herds of 2 to 4 by day; it turns on anyone who hurts it or comes close (question 3442).
  Its carcass gives three times a red deer's meat and an aurochs hide with its own scraped, dehaired and rawhide forms; hunting thins its own stock (`wild_cattle`).
  Its coat and hide pictures are borrowed and recoloured, a first draft (question 3443); its bellow is cut from recordings of cattle, its tame descendants, pitched a little down (Kyle's sound pass, 2026-12-24, question 3444; it still snorts like the boar when it watches or bolts).
- **Trails and regrowth on the litter floor (decided by Block, question 3307 (a), 2026-12-24):** leaf litter wears into trail earth like grass, and bare ground under beeches and lindens takes litter again each autumn instead of greening over with grass.
  First draft on main (pull request 766); `docs/design/wildwood.md`.
- **Beech nut oil (decided by Block, question 3305 (a), 2026-12-24):** beech nuts stay good raw, and three of them press into lamp oil in the screw press, with no cake.
  First draft on main (pull request 904); `docs/design/juicing.md`.
- **Aurochs horns:** the raw horn is on main (pull request 839); the drinking-horn prototype is a first draft on main (pull request 1339; Block approved the prototype, 2026-12-29, following answer 3443).
  Both horn uses stay in the plan: the drinking horn, and an ember horn to carry a fire's embers (decided by Block, 2026-12-30, answering [issue 1340](https://github.com/Bigblock0118/survival-game-name-tbd/issues/1340): "Both").
  The ember horn is not built yet; how it works (what keeps the ember alive inside, how long it lasts, how it sits beside amadou, which already carries an ember through `Embers`) is still to be designed and asked before it is built.
- **Not built yet:** the wild cat and raised boar and red deer stocks (question 3302) and a spring carpet (3304).

## Clashes to line up

- Where a floodplain runs through the wildwood it keeps its own alder carr, flood meadow and silt: no wildwood trees or leaf litter on it (first draft, chosen when the two were merged).
- The sea (pull request 519), the granite moor (pull request 535) and the fen and bog also change world generation and `SaveSystem.VERSION`; whichever merges later takes the next number and writes `tests/golden/generation.txt` again.
- Blocks the generator writes must be among the first 64 block states (`BlockRegistry.IDENTITY_MAX`); 7 were free before this branch, which takes 2 (`forest_floor`, `forest_floor_half`).
  The moor's heath and peat and the fen's ground need theirs from the same 5 left.
