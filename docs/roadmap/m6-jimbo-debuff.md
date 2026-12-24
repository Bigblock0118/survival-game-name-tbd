# M6: the Jimbo debuff (a playtest joke)

Part of the plan in `ROADMAP.md`. Record decisions, status and partly built work for this part of the plan here.

## Status

- First draft on main (pull request 528); next step: questions 2900 to 2902.

## Plan

- **Asked for by Block (2026-12-23):** "all players with jimbo in their name will be heavily debuffed", as a joke for playtests, switched on the debug menu and off by default.
- Decided by Block: the switch is in the F6 debug menu and starts off.
- The first draft's choices, open until Block answers them (questions 2900 to 2902, `docs/questions/q2900-jimbo-debuff.md`):
  - Any player whose name contains "jimbo", any capitals, is held back while the switch is on.
  - They walk and sprint 40% slower, every swing of work takes 50% longer, their strikes, throws and shots hurt animals 50% less, their food burns 50% faster and they feel 5 °C colder (question 2900).
  - It never takes items or health away by itself and can't stop anyone moving, working or hitting; hunger and cold only move faster.
  - It is saved with the world, so it stays on after loading, and a save from before loads with it off (decided by Block, 2026-12-23, question 2901 (b); first draft on branch `claude/project-thread-nctu4t`, its pull request).
  - In co-op only the host can switch it, and the host's switch counts for every player, by name.
  - A game on your own has a name only if it was hosted, so the debuff does nothing there otherwise (question 2902).
  - It stays out of the field guide and the HUD: only the debug menu and a line of feedback when it's switched say anything about it.
- Design: `docs/design/jimbo-debuff.md`.

## God mode (asked for by Kyle, 2026-12-24)

First draft on branch `claude/project-thread-y4nvn0`: an F6 Player page switch, per player, nothing hurts and every meter stays full.
See `docs/design/jimbo-debuff.md`.
