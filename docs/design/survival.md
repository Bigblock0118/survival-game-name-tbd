# Survival meters (current design)

Part of "Current design" in `CLAUDE.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- Survival (M3): meters live per player in the authority and step in fixed game-minute steps; numbers live in `data/survival.json`.
  Fire and shelter warm players through `GameAuthority.warmth_sources`.
  Water wets you in proportion to its depth where you stand (soaked at chest height).
  Death drops everything carried where you died and respawns you at the spawn point.
  Energy burn was lowered after the M6 playtest (50 kcal an hour resting, 45 more working).
  Food comes from foraging (M4: wild plants in `data/plants.json`, gathered with E, regrowing over game days) and from F6.
