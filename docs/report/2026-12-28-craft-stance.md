# Hands working a piece (first person)

Asked for by Block (2026-12-28): the working stance and crafting gestures from the animation notes.

## Built

- `CraftStance` moves the first-person hands while a piece is worked: the working hand comes in from the side, both come up to the piece and a free left hand steadies it.
- Each stroke flicks the way the work moved and makes a gesture for the hand move (cut, slice, tie, fit, mix, rub, heat) in place of the tool's swing; a hammer keeps its swing.
- Cuts drop thin shavings instead of the big cube chips.
- The struck piece jolts 5 mm.
- Numbers are in `data/motions.json` "fp_craft".
- `tests/smoke_craft_stance.gd` checks each of these.

## Not built

- Only first person: other players see the same motions as before.
- Times, materials and results are unchanged.
- The host's own effects still play at the start of a gesture, not at its far point.
