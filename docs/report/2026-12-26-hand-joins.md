# Tools put together part by part in the hands (2026-12-26)

Asked for by Block: multipart tools are joined in the two hands, not laid on the ground; the notched axe head comes from knapping (pull request 923).

- The axe head's knapping outline (`axe_head` in `data/recipes.json`) has a notch in each side of the butt; the item is now named "Notched stone axe head".
- The head's icon and ground model show the notches (`tools/items/notched_axe_head_art.py`; the model is in `assets/models/voxel_items_tools.json`, which `VoxelItems` merges over `voxel_items.json`); Block approved the before and after sheet (question 92305). Provenance: `docs/release/provenance/2026-12-26-notched-axe-head.md`.
- `HandAssembly` joins a recipe marked `"in_hands": "joins"` one part at a time with hold R: the stock and its first part make an unfinished piece (`hand_piece`, `data/items/hand_joins.json`), each later part in the off-hand adds to it, and the last required one makes the tool in the hand.
- Marked: the hafted stone axe, ground stone axe and adze, stone knife, stone-tipped spear, flint sickle, harpoon, incisor chisel, and the copper and bronze axe, adze, knife, hoe, pick, hammer, tongs, sickle and socketed axe (Block's card, question 92301).
- Metal tools: the workpiece does the hammering and grinding, then hands the head back ready to haft (`HandAssembly.prepare`, `hands_from`); `Inventory.same_kind` keeps such heads apart.
- Not on the ground: `Crafting.choose` refuses a recipe joined only in the hands, the pick list greys it ("made in your hands"), and `Workpieces.lay_refusal` won't lay stock whose every recipe there is joined in the hands.
- Tests: new found step `tests/smoke_hand_joins.gd`, helper `tests/hand_join_helper.gd`; tests that made these tools on a workpiece now make them in the hands, and the co-op, no-free-items and assembly-look checks that used the axe as a ground example use leather bellows.
- No save version change: no saved field changed meaning; a half-hafted tool laid in an older save still finishes on the ground.
