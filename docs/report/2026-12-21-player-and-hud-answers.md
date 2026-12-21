# One life, hit marks and Shift+E (2026-12-21)

Block's 2026-12-21 answers to questions 1062, 1112 and 1160, built on `claude/project-thread-27kcd0`.

## One life only (question 1062)

- New game has a "One life only" switch. A world made with it is a one-life world: the first death ends it.
- `OneLife` (new, `scripts/gameplay/one_life.gd`) keeps `GameAuthority.one_life` (`on`, and once over `ended` with who, cause and when), saved in the authority state. A save without it reads as an ordinary world, so the save version stayed.
- On the first death the end screen shows (only Main menu); the world's `world.cfg` is marked ended (`SaveSlots.mark_ended`), so the start screen shows "Ended: ... died of ... on Day N" and can't load or continue it. Delete still works. No more saves are made after the end.
- While it lasts, Load last save (F9, Esc menu) is refused and the Older saves list is hidden.
- Co-op: any death ends it for everyone. The dying client gets the state in `_h_died`, the others through `NetSync` shared state `one_life`; their end screen names who died.
- Choices not in Block's answer are questions 1390 to 1392.

## Hit direction marks (question 1112)

- `HitMarks` (new, `scripts/ui/hit_marks.gd`): a red mark on the screen edge toward what threw you, for 1 s, from the knockback's push, so bites and burns show one and stings and arrows don't (question 1393). It turns with the view and sits on the screen's edge ellipse, in the content scale, so it follows HUD size and widescreen.
- Numbers: `data/survival.json` "hurt_look" `mark_*`.

## Shift+E (question 1160)

- Shift+E on a pile takes one inventory stack's worth (`Interactions.take_count`); the target carries `"stack": true`, forwarded like any E, so co-op needs no new request. Hold E is unchanged (whole pile; question 1394 asks Block to confirm).
- The target box shows "Shift+E: Pick up a stack", the F1 help and the field guide say so.

## Tests

`tests/smoke_player_hud_answers.gd` (step `smoke_player_hud_answers`, 74 checks).
