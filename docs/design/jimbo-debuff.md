# Jimbo debuff (a playtest joke)

Asked for by Block (2026-12-23). First draft; all of it may change.
Plan and open questions: `docs/roadmap/m6-jimbo-debuff.md`, questions 2900 to 2902.

- `Jimbo` (`scripts/gameplay/jimbo.gd`) holds it all; the switch is authority metadata (`Jimbo.META`), saved with the world as "jimbo" in the authority's save (`Jimbo.to_save`, `from_save`; Block, question 2901), so a world saved with it on loads with it on; a save from before has no key and loads with it off (no save version change), and a new world starts with it off.
- The F6 debug menu's Player page has the switch (`DebugMenu._jimbo_row`), what it does in percentages (`Jimbo.effects_text`, the temperature through `Units.temp_diff`) and who it holds back now (`Jimbo.affected_text`).
- `GameAuthority.debug_set_jimbo` calls `Jimbo.switch`, which tells whoever switched it and each Jimbo in the game.
- A player is held back when the switch is on and their player name (`players[pid]["name"]`) contains `name_has` from data/survival.json "jimbo", any capitals (`Jimbo.applies`).
- Where each part bites:
  - Speed: `GameAuthority.speed_factor` times `walk_mult` (walking, sprinting, swimming and climbing).
  - Work: `GameAuthority.swing_seconds` times `work_time_mult` (the client's pace), and `_rate_ok` times the same (the host's check), so every swing of work takes longer.
  - Strikes: `Hunting._hit` times `strike_mult` (strikes, thrusts, throws and shots that hit an animal).
  - Hunger: `Survival.step`'s food burn times the context's `burn_mult` (`hunger_mult`, set in `PlayerSurvival.step_all`).
  - Cold: `PlayerSurvival.step_all` takes `colder_c` off the player's warmth for the meters only; the HUD's warmth lines don't show it.
- `Jimbo.validate` (called by `GameData`) refuses numbers that would stop a player moving, working or hitting.
- Co-op: only the host can switch it; `ReplicaAuthority.debug_set_jimbo` refuses on a client and it isn't in `FORWARDED`.
  The host's switch reaches clients through `NetSync`'s shared state key "debug" and the welcome snapshot's "jimbo", so a client's own walking and swing pacing follow it; the host applies the rest.
- No field guide page and no HUD line, on purpose: it is a debug joke, not part of the game.
- Smoke test: `tests/smoke_jimbo.gd` (step `smoke_jimbo`), with the save round trip.

## God mode (asked for by Kyle, 2026-12-24)

- A second F6 Player page switch, per player (`GodMode`, `DebugMenu._god_row`, `GameAuthority.debug_set_god`).
- While on, `Survival.hurt` skips harm for that player and `GodMode.keep_all` (from `PlayerSurvival.step_all`) holds every meter full.
- Never saved: `GameAuthority.to_save` drops the mark from the vitals.
- Co-op: each player switches their own when the host lets joined players use the debug tools (`ClientDebug`, Block, 2026-12-25); `debug_set_god` is in `ReplicaAuthority.FORWARDED`, and the host refuses it from a joined player while that switch is off.
- Opening F6 sets the checkbox from `GodMode.shown_on`: the host's switch list, or on a client (which never gets the host's metadata) the player's own `god` mark, which reaches clients with the vitals.
- Smoke test: `tests/smoke_god_mode.gd`.
