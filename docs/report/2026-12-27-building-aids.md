# Building aids, round 2 (2026-12-27)

Branch `claude/project-thread-1owzwu`, pull request 951.
Asked for by Block's playtest of 2026-12-26 ("building parts are confusing and hard to place in a way they actually work"); he chose option B on question 95101.

## What changed

- A room that leaks shows where: `Shelters.room_at` returns the open gaps ("gaps", one box of room cells per opening), and `LeakMarkers` outlines them in red while the player stands in a partial shelter (`Main` feeds it with each structure check).
- A placed beam or rafter's target box says its span against its limit and "Held well", "Near its limit" or "Over its limit" (`BuildHints.run_line`).
- No rule, recipe or save format changed, so the save version is untouched.

## Not in this build

- Colouring beams in the world by load and the "what would fall" warning before a swing; see `docs/roadmap/building-simplification.md`, "Round 2 progress".

## Tested

- `tests/smoke_build_aids.gd` (new step `smoke_build_aids`) passes alone.
