# Sheets 01-06, foraged food and farming as voxel models (2026-12-18)

Asked for by Block on 2026-12-18 ("work on the rest": convert the last smooth models); branch `claude/project-thread-kezgxs`.

- 108 items that still used smooth pack models are hand-built in Block's sheet 12 voxel style, with new icons rendered from the same models (art generator `items_packs_voxel.py`, ground models through `export_voxel_items.py`).
  - Sheets 01-06 (76): hides and pelts in each state for beaver, fox, wolf, red and roe deer, boar and hare (fur up, flesh side with a fur fringe, bare, brained, smoked fur, stiff amber rawhide), leather, rotten hide, clothes laid flat or folded, belts, pouches, bags, animal parts, honey foods, hives and the pit liner.
  - Foraged food (16): beeswax, honeycomb, grubs, eggs, crayfish, mussels and snails, raw and cooked.
  - Farming (9 plus the held hoe): ears, grain, seed, flour, flatbread and gruel.
- Torches, the fat lamp, the incisor chisel and the wooden hoe are cells in their pack model's frame, so grip and flame stay where they were; the fat lamp sits upright on the ground.
- Placed hives and bags draw the same voxel model (`EntityViews._voxel_placed`); a box model built lying down no longer gets the pack's `lie` turn, which stood cloaks and tunics on end.
- The pack `.glb` files are no longer loaded (also skipped by `prewarm_models`) but stay on disk (question 700).
- Tests: `tests/smoke_voxel_look.gd` (every item has its voxel model, held torch and lamp, a flat cloak, a placed hive); `tests/smoke_pack_items.gd` now samples sheets 15 and 16 only.
- Left: wild cereal plants, fireplace, sled, tall grass and tree packs (questions 701-702).
