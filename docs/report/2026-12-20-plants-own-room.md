# Plants no longer come up inside each other (2026-12-20)

Asked for by Kyle ("I noticed plants spawning inside each other"), on branch `claude/project-thread-3cpu7u`.

## What the player sees

- A wild plant (nettle, yarrow, a hazel bush, a nest) no longer stands inside a clump of tall grass: the grass on its block is gone, and it grows back if the plant is dug up.
- No plant comes up inside a tree trunk or under a fallen log any more, in a new world or when plants spread during play.
- A fire, trap, store, rack, woodpile, mortar, compost bin, hive, hot-stone pit or building piece can't be placed on tall grass any more: "Tall grass grows here: pull or cut it first." (decided by Kyle). Once it's placed, the grass doesn't grow back under it. Items you set down still lie pressed flat in the grass.
- About 200 of the 14,350 generated plants on the test seed were in a trunk or under a log, and they are gone; every other plant is where it was.

## How it works

- Tall grass grew on every grass block (about 70% of them), and almost every land plant is placed on a grass block, so most plants stood in a grass clump.
  `TallGrass.cleared_at` now says a plant stands on a block; `at_block` (pulling) and `TallGrassView` (drawing) leave that block's stand out.
  The view's per-column item hash now covers the plants in the column too, so a spread stand or a dug-up plant redraws it.
- Trees stand at block centres like plants, and the generator never checked a plant's block for a trunk.
  `GenPlacement._free_site` refuses a tree's block, and one under a fallen log (`log_over`, the same deadfall the column places, from trees up to `TREE_MARGIN` away), for clumped plants and marsh plants.
- `TallGrass.CLEARS` lists the placed things that take their block the same way (`clears`, wild fires left out), and `TallGrass.placing_blocked`, asked by `PlaceUses.route`, refuses those placements on a stand grown past `min_growth`.
- `PlantSpread._site_near` also refuses a tree's or stump's block and a spot under a log (`_clear_of_wood`).
- Save version 41 → 42: fewer generated plants shift generated entity ids, so worlds made before this don't load.
- New smoke step `smoke_plant_room` checks the generated world, the grass under a plant (pulling and drawing), spread beside a stump and under a log, and a fire refused on tall grass then laid once it is pulled.
