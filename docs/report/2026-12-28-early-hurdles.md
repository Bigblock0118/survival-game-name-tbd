# Early hurdles for a new player (2026-12-28)

Asked for by Block, after a check of the path from a new world to night 3 (question 105101).

- A bough, thatch or bark roof now rests on brush walls (`carries` and `light_only` in `data/blocks.json`, like a pole upright).
  Three brush walls round a space one block wide with 3 bough pieces laid from outside are a Shelter.
- The other next-step hints show beside the shelter start step, which lasts until a shelter stands.
- The hafted axe hint says to join the parts in the hands with R, and to knap a third stone for the head.
- The rain and snow message says to light the fire again with new tinder and that a roof over it keeps the weather off.
- The shelter step and hint name a door as a later upgrade.
- The shelter step and hint name sod or dirt blocks cut with a wooden spade first, brush walls second (Block's pick on a building card, the same day).

No save format or world generation change.
Smoke checks: `tests/smoke_early_hurdles.gd`; updated on purpose: `tests/smoke_hints.gd` and `tests/smoke_start_tips.gd`.
Not seen on screen by a person yet.
