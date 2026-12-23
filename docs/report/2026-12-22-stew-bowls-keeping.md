# Stew in bowls and kept hot (questions 2003 and 2004)

Built 2026-12-22 in pull request 509 (branch `claude/project-thread-okjc6g`) from Block's card answers to questions 2003 and 2004 (`docs/questions/q2000-one-pot-stews.md`), on top of the one-pot stews first draft (pull request 447).

- **Each portion carried needs a bowl (question 2004).**
  E on a fire ladles one portion of stew into each wooden, bark or clay bowl carried, in the bowl's own slot, and the portion keeps the bowl's stack (`Stews.give`).
  With no bowl E says so and the stew stays in the pot; with fewer bowls than portions the rest waits in the pot.
  Portions in bowls never stack, weigh the bowl too, and are labelled "(in a wooden bowl)".
  Eating one leaves the empty bowl in its slot; stew that rots in its bowl is tipped out, leaving the bowl.
  Stew portions from older saves (no bowl) still eat as before, with a bowl carried.
- **Kept hot under a lid (question 2003).**
  Stew in a lidded fired clay pot on a fire with flames or embers spoils at a quarter of the reference rate whatever the fire's warmth (`kept_hot_mult` in `data/fire.json` "stew"), so it stays fresh about four days instead of one and rots after about eight.
  Open, or once the fire is out, it spoils as before; the fire's pot line says when the lid keeps it hot.
- Field guide: the stews page gains "Bring bowls" and "Keep it hot".
- No save format change: the new `bowl` key on a stew stack is optional, and older saves load as they were.

Tests: `tests/smoke_stews.gd` (77 checks with the target hints step), full smoke test, boot test.
