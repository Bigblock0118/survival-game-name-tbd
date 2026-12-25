# Bank cobbles, hammerstones and the start tips (2026-12-25)

Asked for by Block after playing the build from `main` b2bbe186.
First draft on branch `claude/project-thread-ibolj0` (pull request 870).

## What Block asked

- The start tips were "too vague and don't start you directly towards first night survival".
- "The hammerstone should be made by striking a hard stone on a rock to shape instead of being a separate stone in the world to make early game easier to understand."
- Which stones: "Only hard stones" (card): granite, quartzite and basalt; limestone is refused as too soft.
- "make the round stones the same item as the other stones" (Block, 2026-12-25, after the first draft gave them an item of their own).
- "flakes should have a more blade shape, be able to add a handle, and use a pressure flaker to make a higher quility"; on the handle he chose "Glue or cordage, either" on a card.
- "hammerstones should be clearly refined frome the stone shape".
- The tips follow his outline: "basic controls for 45s, then 1- find 3 solid stones near the river or mountains 2- strike one on a solid rock face to shape it into a hammerstone 3 use your hammerstone to knap one stone into a hand axe and the other into a crude knife...", improved for clear structure and phrasing.

## What was built

- **Bank cobbles are knapping stones.** The river-worn cobbles on stream and river banks and gravel bars (granite, limestone, quartzite or basalt, by `GenPlacement.cobble_stone` as before) now lie as the knapping stone item (`chert_nodule`), the same item as the chert, flint and other stones, never as ready hammerstones.
  The knapping stone's `by_material` gains granite ("Granite cobble") and limestone ("Limestone cobble"), with their colours, the palettes a laid one is drawn in, icons and ground models (`data/textures/bank_cobbles.json`; drawn by `tools/items/bank_cobble_art.py`, the models lines of `assets/models/voxel_items_extra.json`).
  Only an old knapping camp still leaves a hammerstone.
- **Striking a hammerstone.** `strike_hammerstone`: lay a cobble on solid rock (made only on the stone surface) and strike it by hand in two stages; the hammerstone keeps the stone.
  A recipe can now list `stones` with a `refuse` text (`Crafting.stone_refusal`): the hammerstone takes granite, quartzite and basalt; limestone is refused as too soft and chert, flint, quartz and obsidian as too brittle, and the pick list shows the choice greyed with the reason.
  The knapping recipes (sharp flakes, the hand axe, the axe and adze heads, the scraper) take only the stones that flake (chert, flint, quartzite, quartz, basalt, obsidian), so a granite or limestone cobble isn't knapped.
  `MaterialAdvice` passes on only a recipe's `stones`, so the hammerstone's best materials are granite, quartzite and basalt and the knapped heads' the stones that flake.
- **Raw-stone recipes take a cobble** instead of using up a hammerstone: the stone map, the grooved maul, the rubbing stone and the stone mortar take a granite, basalt, quartzite or limestone knapping stone (the stones the hammerstones they used to take could be); a net's two sinkers take any two knapping stones; hot-stone boiling heats knapping stones and hammerstones as before (`fire.json` `stone_items`).
- **Blade flakes.** The sharp flake's icon, ground model (`tools/items/flake_blade_art.py`) and held model are a long, narrow blade with two ridges down its back, recoloured for each stone as before.
  Striking flakes off a stone or a core has an optional last step, pressure-flaking their edges (`"flake"` tool, bonus x1.08), done when a pressure flaker is carried, as for points and scrapers; both recipes name `"skill": "knap"`, so they stay in the guide's Knapping folder.
- **A handle on a flake.** The stone knife's binding is marked `unless_glued` (`Crafting.optional_now`): glued with pitch, tar or hide glue, the flake needs no cordage, glued alone it takes `Crafting.GLUE_ALONE` (x0.95), and glued and bound holds best; `Crafting.all_uses(r, glued)` and `Workpieces.glue_carried` keep the pick list and the hands from asking for cordage when glue is carried, and `GameData` refuses an `unless_glued` step with no glue step before it.
- **The hammerstone looks shaped.** Its icon and ground model (`tools/items/hammerstone_art.py`) are a squat loaf with straight sides, flat pale pitted striking ends and a grip dimple, beside the cobble's smooth egg; the held model is a pecked cylinder with pale ends; the recipe's second step batters both ends flat.
- **Teaching.** The ladder's hammerstone step sends the player to a hard cobble by the streams, then (with a knapping stone carried) to strike it on solid rock; a thought on the knapping stone about striking a hard cobble; the guide's "Your first day", water edges, hot stones and mortar lines and the hammerstone's source; the loading tip.
- **Start tips** (`StartTips`): the basic controls alone for 45 seconds, then Block's steps 1 to 3 (stones, the hammerstone, a hand axe and sharp flakes) and steps 4 and 5 continuing his outline to the first night (tinder and the fire drill, the fire, raw timber, sleep).
  The steps show one at a time and each stays until its task is done or H skips it (Block, 2026-12-25: "Each tip 1- should stay up until that task is completed, or skipped"); the step reached is kept per world, so a reload carries on.
  "A crude knife" is written as Sharp flakes, the game's first cutting tool; the stone knife needs a handle and cordage.

## Save version

`SaveSystem.VERSION` 87: world generation lays knapping stones (granite, limestone, quartzite or basalt cobbles) where it laid hammerstones (`tests/golden/generation.txt` written again).

## Tests

New found steps `smoke_flake_blades` (the blade's shape, pressure-flaked flakes better, the knife glued alone, bound alone and both, glued and bound best, the hammerstone's loaf), `smoke_bank_cobbles` (generation, no round stone item, the recipe, limestone and chert refused, granite not knapped, bare ground refused, granite, quartzite and basalt struck by hand, raw and knapping recipes, hot stones, the hint) and `smoke_start_tips` (pages fit the box, controls first for 45 seconds, Block's order, quoted recipe names); the generation count, ford cobbles and stone map in `smoke_test.gd`, the bank check in `smoke_hints.gd` and the stone lists in `smoke_material_advice.gd` follow the change.
