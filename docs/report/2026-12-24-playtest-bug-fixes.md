# Stone Age playtest: the untaken plain bugs (2026-12-24)

Findings 9, 14, 19, 22, 25 and 27 of the Stone Age playtest on Block's PC, which no other pull request had taken (Block's work, vault task T-0143 triage).
Finding 26 (a lit fire hidden under items dropped on it) waits for Block's or Kyle's choice of whether items may land on a lit fire at all, so it is not in this branch.
No rates, thresholds or save data change, so the save version stays.

- Finding 9: right-clicking a stick or stock onto a block's side now says "Aim at the top of the ground, a rock, a stump or a log to lay it there, not at a side." instead of "Lay it on top of something...", which read as a refusal while aiming at the ground (`Workpieces.surface_at`).
- Finding 14: the F6 spawner (and the inventory's material lines) call the one wooden part of raw timber, planks, posts, wedges, the mallet, the rammer, plank boxes, sledges, doors, shutters and the box trap "Wood", not "Spade blade" (`"label": "Wood"` in `data/items.json`, as the trough, pail, canoe and paddle already had); the spade and hoe keep "Spade blade".
- Finding 19: food a fire can't take, right-clicked while aiming at a fire, says to aim away from the fire to eat it, in the right-click line (`FireHints.rmb`) and in the refusal (`Fires.add`); 13 lines of the target-hints golden file change for acorns and tallow held at a fire.
- Finding 22: Esc closes the field guide from its search box too (`GuidePanel.close_requested`, connected in `WorldStart`); the box had kept the key.
- Finding 25: opening the inventory fills the goals list before it shows (`InventoryPanel.open`), so it no longer flashes old goals for a second.
- Finding 27: debug items that don't fit land on the ground in front of the player, each pile beside the last and away from fires (`GameAuthority._debug_drop_spot`), instead of all at the player's feet.
  Debug only; on a co-op client the request goes to the host as before (`debug_give_stack` is forwarded) and the host places the piles.

Tests: new step `smoke_playtest_bug_fixes` (`tests/smoke_playtest_bug_fixes.gd`), and `tests/golden/target_hints.txt` rewritten for finding 19.
