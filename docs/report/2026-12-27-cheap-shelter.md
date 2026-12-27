# Cheaper first shelter (question 95103)

Block asked on a card (2026-12-27) to hint the cheap shelter and cut the wattle weave's cost.

- Start tip 6 and the shelter hint now name pole uprights, brush walls (2 stakes, 4 sticks, 5 boughs) and a bough roof as the cheapest shelter.
  Holding brush walls, or boughs with pole uprights, gives its own line (`shelter_brush`).
- One wattle weave takes 32 willow rods and 8 poles for its 4 panels, down from 48 and 12: a pen hurdle's 8 rods for each panel.
  No item or recipe id changed, so no save version change.
- Checks: `tests/smoke_hints.gd`, `tests/smoke_start_tips.gd`, `tests/smoke_test.gd` (the recipe line) and `tests/smoke_night3_run.gd`.
