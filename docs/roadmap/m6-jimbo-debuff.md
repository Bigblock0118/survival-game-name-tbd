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
  - It is saved with the world, so it stays on after loading, and a save from before loads with it off (decided by Block, 2026-12-23, question 2901 (b); first draft on main (pull request 796)).
  - In co-op only the host can switch it, and the host's switch counts for every player, by name.
  - A game on your own has a name only if it was hosted, so the debuff does nothing there otherwise (question 2902).
  - It stays out of the field guide and the HUD: only the debug menu and a line of feedback when it's switched say anything about it.
- Design: `docs/design/jimbo-debuff.md`.

## Block prank (shown in game as "Calm Seas")

- **Asked for by Kyle (2026-12-24):** a second playtest joke beside Jimbo's switch in the F6 debug menu: anyone with "block" in their name is hit by lightning and gets fires at their feet; off by default, not saved.
- Decided by Kyle: only names containing "block" (any capitals); no typed list of names.
- Decided by Kyle (2026-12-24): any player in a co-op game can flip the switch, not only the host, so the host can't hold it off for joiners; the last change wins, the host's too.
- First draft on main (pull request 726); my choices, open until Kyle says otherwise: a strike about every 30 s that never takes health below 10, a fire at the feet about every 45 s, the real `Lightning.strike` at the player plus a bolt and flash drawn on the host or solo screen, sent to every co-op client too.
- Design: `docs/design/block-prank.md`.

### Remove before release (asked for by Kyle, 2026-12-24)

- The Block prank is a joke for playtests: take it out before a release.
- Every place it lives has a `# PRANK: remove before release` comment; find them all with `grep -rn "PRANK: remove" scripts tests`.
- Files to delete: `scripts/gameplay/block_prank.gd`, `tests/smoke_block_prank.gd`, `docs/design/block-prank.md` and its line in `CLAUDE.md`, the "data/survival.json" `block_prank` entry.
- Lines to take out: `GameAuthority` (`prank_struck`, `debug_set_block_prank`, the `BlockPrank.step` call), `ReplicaAuthority` (the `FORWARDED` entry and override), `NetSync` and `NetSession` (the "block_prank" state, `host_prank_struck`, `_h_prank_struck`), `main.gd` and `world_start.gd` (the `prank_struck` connections), `WeatherView.show_prank_strike`, the "Calm Seas" toggle in `debug_menu.gd` and the step row in `tests/smoke_test.gd`.

## God mode (asked for by Kyle, 2026-12-24)

First draft on branch `claude/project-thread-y4nvn0`: an F6 Player page switch, per player, nothing hurts and every meter stays full.
See `docs/design/jimbo-debuff.md`.
