# Mud and topsoil over subsoil

Item 5 of the six terrain additions Block approved on 2026-12-27 from the missing-blocks report ("these are good additions we can start on now as well"), built now while Kyle is away ("we are building them now kyle is waiting on a credit reset to go back to working on this project").
Started as a draft pull request on branch `claude/project-thread-uiwbl5` (owner: Block).

## Status

- Decided by Block (2026-12-29, question 98804): bare subsoil can be tilled but farms poorly, as built.
- First draft on main (pull request 988): subsoil and mud blocks and items, the generator (subsoil layer, mud on pond and lake floors and low shores, estuary flats), mud as soft ground, tilling bare subsoil, cob, daub and mud brick recipes from subsoil and mud, field guide page, check `tests/smoke_mud_topsoil.gd`, a ground heap model for each item.
- Decided by Block, 2026-12-27 (cards): own items, poor to farm, cob base (question 98801 (a)); soft like the bog (98802 (a)); still water, low shores and estuaries (98803 (a)).
- Art OK'd by Block, 2026-12-27 (`previews/mud-topsoil/mud_subsoil_v1.png`: "the art is good").
- Waiting: a look at the real game's colours on a graphics card.
- How it works now: `docs/design/mud-and-topsoil.md`.

## What and why

- **Topsoil over subsoil.** Today every soil column is turf on dirt on rock: the same dirt block all the way down, however deep you dig.
  Soil in the real world has layers: dark, humus-rich topsoil, then paler, stonier, clay-rich subsoil, then weathered rock.
  Showing that gives digging something to find, gives the farming nutrients a visible cause (strip the topsoil and the ground is poor) and gives later cob, daub and brick work an earth that matches its real recipe (cob and adobe are made of clay-rich subsoil).
- **Mud and mudflats.** There is no wet, soft earth: ponds, lakes and sea shallows are sand, gravel or clay, and "mud" exists only as a footprint kind and as a word for fish beds.
  Mud fills that gap on the beds of still water, on muddy shores and, where a river or stream reaches the sea, on the estuary's flats that the tide uncovers.
  It is the ground Kyle's salt marsh and estuary plan (`docs/roadmap/biomes.md`, "Shores along Kyle's coast") names as "mudflats", built here so his shore work can stand on it.

## Fit with Kyle's plans (checked on main 5eb272ca, 2026-12-27)

- **Fen and bog** (`docs/roadmap/fen-and-bog.md`, pull request 556 on main): the fen's ground is peat and bog moss; mud adds nothing there except on the beds of the fen lake's own shallows, which this branch treats like any pond bed.
  Bog iron (questions 3105 and 3106) stays Kyle's and is separate (it waits for the iron ore pull request 982).
- **Floodplain** (`docs/roadmap/floodplain.md`, pull request 582 on main): its deep alluvial silt is 6 blocks of topsoil.
  Question 3431 (should silt have its own block) is Kyle's and stays open; this branch keeps the plain's soil as topsoil all the way down (no subsoil layer), which is what makes deep silt visibly the richest ground, and does not add a silt block.
- **Shores** (`docs/roadmap/ocean-and-coasts.md`, pull request 519 on main): salt marsh plants, samphire, oysters and the rest of the salt marsh stay Kyle's. This branch adds only the mud ground at river and stream mouths; the plants that would grow on it, and mud-dwelling shellfish, are for him to add.
- **Farming** already has soil nutrients (`docs/design/farming.md`, `SoilNutrients`): this branch adds two ground kinds to `data/soil.json`, it changes none of the nutrient rules.

## Not built here

- Salt marsh plants, samphire, oysters, mud-dwelling fish or birds (Kyle's shores).
- Bog iron, the silt block (Kyle's questions 3105, 3106 and 3431).
- Drying mud into cracked earth in a drought, quicksand and sinking.
- Erosion that strips topsoil from slopes over time.
