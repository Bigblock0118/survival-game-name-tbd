# Decayed old camps (2026-12-21)

Asked for by Block (2026-12-21, answering question 1211: the first camp whole, most others fallen in to different degrees, whole ones rare; and the current camp items are the baseline, with some camps having more and decayed ones more or less at random).
Branch `claude/project-thread-rirafi`, draft pull request.

- What changed: a generated lean-to camp rolls one of five states from the world seed: whole, weathered (middle thatch gone), sagging (one side down), fallen (mostly down, one side's posts and beam left) or ruin (a post's foot).
  The first camp near the spawn always stands whole with the baseline loot.
  What fell lies about as ordinary items (thatch, poles, panels, posts, a beam, leaf litter) and can be reused to mend the lean-to.
  Every other camp's loot is the baseline varied at random: bigger or smaller stacks, a tool sometimes missing, sometimes a few extras by the fire.
- How it works: `Camps.whole_blocks`, `Camps.lean_to_blocks` (what stands), `Camps._roll_decay`, `Camps.loot_for`, `Camps._fallen_items`; numbers in `data/discovery.json` "camps" ("decay", "loot_vary"), validated by `GameData`.
  Camps are still found through `Camps._sites_near` when a column is stamped; sites stay generated (never saved), so there is no save version bump.
- Camps as respawn points: a whole lean-to is a camp as before once a fire pit is near; a decayed one needs its thatch mended first (its roof over the bed is gone).
- Tests: `tests/smoke_camp_decay.gd` (step `smoke_camp_decay`): the first camp whole; the roll's proportions; every state stamped with exactly the pieces that stand and each held up; the bed; fallen items; loot varying around the baseline.
- No new art: pieces and items are the lean-to's own.
- Open: questions 1370 to 1375.
