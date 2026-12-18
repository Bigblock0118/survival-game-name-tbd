# Copper path end-to-end check (2026-12-18)

Asked for by Block (2026-12-18), on branch `claude/project-thread-eqc44i`: a playtest-readiness check of the copper path, from stone tools to a cast and hafted copper axe, on main after PR 240.
The copper pick, adze, tongs and furnaces (PR 242) merged while it ran; main was merged in, and the pour carries wooden tongs as question 657 needs.

What was checked:
- A new smoke step, `smoke_copper_path` (`tests/smoke_copper_path.gd`), runs the path through the same requests the game makes, with game time passed through the authority so the real fire, charcoal mound, drying and pit firing all run as in play.
  It breaks copper ore with an antler pick and scoops it, crushes it with a maul, washes the crushed ore in a pan, chars a woodpile of 24 oak firewood under earth, kneads fireclay, coils a crucible, shapes a clay axe mould, dries both, pit-fires them in a wood fire lit with a drill, smelts ore in a charcoal fire fed by hand, pours with wooden tongs carried (ready for question 657 in PR 242), and hammers, grinds and hafts the casting into a copper axe.
  It also reports how far the nearest copper ore near the surface lies from the start (78 m on the test seed).
- Every item on the path has a recipe or a source, an icon and a field guide page.

Fixed on this branch:
- Copper smelted from ore or nuggets came out at quality 0: raw material has no quality (`Quality.NONE`, -1), and the crucible averaged that in as a number, so every casting came out at less than half its mould's quality (a copper axe at about 36, below a stone axe).
  `Smelting.charge_q` now counts a piece with no quality as 50, as the code's own default meant; the same axe now comes out at about 56.
  The shaft furnace (PR 242) read charge quality the same way and now uses `Smelting.charge_q` too.
- The field guide's fireclay page said melting copper "needs a furnace and bellows, which come later"; it now says a charcoal fire alone melts it and bellows only make it quicker, as the smelting page does.

Block's answers, built on the same branch (questions 680 to 682):
- Grog: a sound fired pot or bowl laid on a stone (Shift + right-click, now also for an empty pot) breaks up with a hammerstone into potsherds.
- Cost: a charcoal mound gives about 6 times as much charcoal (24 oak firewood make about 160, two lots' worth instead of a third of one); charcoal stacks to 96.
- Hints: the next-step hints, Current goals, inspect thoughts and the guide's tool stages page go on through the copper age.

Found, not changed (smaller notes):
- One copper tool still takes about 13 lumps of copper ore.
- Journal suggestions follow recipes only, so they go quiet at the crucible and moulds.
- Clay moulds are a steps recipe, so no temper is ever kneaded in: they always fire as untempered clay (about 12% crack), then crack 15% a pour.
- On the ground, crushed ore, picked ore and fireclay are drawn as plain piles and rocks; the rest of the path has its own models.
- Item pages for things used outside recipes (malachite grains, picked ore, charcoal, the crucible, moulds) have no "Leads to" line, only "Read more" links.
- The "Best materials" lines on the mould and cast head pages list odd materials (chert first for a cast copper head).

Tested: `smoke_copper_path`, `smoke_smelting` and `test_guide` pass (`--only`); full smoke and boot test before the push.
