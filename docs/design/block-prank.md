# Block prank (a playtest joke)

Asked for by Kyle (2026-12-24), a friendly joke on his co-developer Block. First draft; all of it may change.

- `BlockPrank` (`scripts/gameplay/block_prank.gd`) holds it all; the switch is authority metadata (`BlockPrank.META`), never saved, so every world starts with it off.
  Off, it keeps and counts nothing: `step` returns at once and its timers are gone (Block, 2026-12-28: it stays for development and playtests).
- The F6 debug menu's Player page has the switch (labelled "Calm Seas" in game, a joke disguise asked for by Kyle) beside the Jimbo one (`DebugMenu._block_toggle`).
- A player is picked when the switch is on and their player name contains "block", any capitals (`name_has` in data/survival.json "block_prank").
- Every `strike_s` seconds (about 30, a little random) a picked player is struck by lightning: `damage` health off, never below `min_health`.
- Every `fire_s` seconds (about 45) a wild fire is lit at their feet through `FireSpread.ignite`, so it burns out and goes out in rain like any grass fire.
- The strike calls `Lightning.strike` at the player (a roll of 1, so it starts no extra fire) and emits `prank_struck`, which `WorldStart` hands to `WeatherView.show_prank_strike` (flash, thunder, bolt); it is sent to every client (`NetSession.host_prank_struck`), so a joined Block sees and hears it too.
- Any player can flip it (asked for by Kyle, 2026-12-24, so the host can't hold it off for joiners): `ReplicaAuthority.debug_set_block_prank` forwards to the host (`FORWARDED`), which applies it for everyone, and the last change wins, the host's too.
- The host applies the strikes; the switch reaches clients through `NetSync`'s shared state key "debug" and the welcome snapshot, and the bolt is sent to every client.
- No field guide page and no HUD line, on purpose.
- Smoke test: `tests/smoke_block_prank.gd` (step `smoke_block_prank`).
