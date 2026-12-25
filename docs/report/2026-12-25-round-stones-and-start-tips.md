# Round stones, hammerstones and the start tips (2026-12-25)

Asked for by Block after playing the build from `main` b2bbe186.
First draft on branch `claude/project-thread-ibolj0` (pull request 870).

## What Block asked

- The start tips were "too vague and don't start you directly towards first night survival".
- "The hammerstone should be made by striking a hard stone on a rock to shape instead of being a separate stone in the world to make early game easier to understand."
- Which stones: "Only hard stones" (card): granite, quartzite and basalt; limestone is refused as too soft.
- The tips follow his outline: "basic controls for 45s, then 1- find 3 solid stones near the river or mountains 2- strike one on a solid rock face to shape it into a hammerstone 3 use your hammerstone to knap one stone into a hand axe and the other into a crude knife...", improved for clear structure and phrasing.

## What was built

- **Round stones.** The river-worn cobbles on stream and river banks and gravel bars now lie as `round_stone` items (granite, limestone, quartzite or basalt, by `GenPlacement.cobble_stone` as before), never as ready hammerstones.
  Only an old knapping camp still leaves a hammerstone.
  The item, its source line and its art are in their own files (`data/items/round_stones.json`, `data/guide/round_stones.json`, `data/textures/round_stones.json`; icon and ground model by `tools/items/round_stone_art.py`, the model a line of `assets/models/voxel_items_extra.json`).
  It is named "Round stone", since "Quartzite cobble" is already the quartzite knapping stone's name.
- **Striking a hammerstone.** `hammerstone_from_round_stone`: lay the round stone on solid rock (made only on the stone surface) and strike it by hand in two stages; the hammerstone keeps the stone.
  A recipe can now list `stones` with a `refuse` text (`Crafting.stone_refusal`): a limestone round stone shows the choice greyed with "Limestone is too soft..." and choosing it is refused.
  `MaterialAdvice` passes on only a recipe's `stones`, so the hammerstone's best materials are granite, quartzite and basalt.
- **Raw-stone recipes take a round stone** instead of using up a hammerstone: the stone map, the grooved maul, the rubbing stone, the stone mortar and a net's two sinkers; hot-stone boiling heats round stones as well as hammerstones and chert stones (`fire.json` `stone_items`).
- **Teaching.** The ladder's hammerstone step sends the player to a hard round stone by the streams, then (with one carried) to strike it on solid rock; a thought on the round stone; the guide's "Your first day", water edges, hot stones and mortar lines and the hammerstone's source; the loading tip.
- **Start tips** (`StartTips` pages): the basic controls alone for 45 seconds, then Block's steps 1 to 3 together (stones, the hammerstone, a hand axe and sharp flakes), then steps 4 and 5 continuing his outline to the first night (tinder and the fire drill, the fire, raw timber, sleep), each page as the one before fades.
  The tips box holds 4 at once (`HUD.MAX_TIPS`).
  "A crude knife" is written as Sharp flakes, the game's first cutting tool; the stone knife needs a handle and cordage.

## Save version

`SaveSystem.VERSION` 87: world generation lays round stones where it laid hammerstones (`tests/golden/generation.txt` written again).

## Tests

New found steps `smoke_round_stone` (generation, the recipe, limestone refused, bare ground refused, granite, quartzite and basalt struck by hand, raw recipes, hot stones, the hint) and `smoke_start_tips` (pages fit the box, controls first for 45 seconds, Block's order, quoted recipe names); the generation count in `smoke_test.gd`, the bank check in `smoke_hints.gd` and the hammerstone materials in `smoke_material_advice.gd` follow the change.
