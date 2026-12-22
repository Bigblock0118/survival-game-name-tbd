# Footstep volume default (2026-12-22)

Asked for by Block: "set footstep volume lower 10 sounds more realistic", clarified the same day as "10 on the volume slider".

- The Footsteps slider (Options, Sound, `sound/footsteps`) now starts at 10 on its 0 to 100 scale instead of 100 (`scripts/data/game_settings.gd`). That is 10%, about -20 dB on the Footsteps bus, not a 10 dB cut.
- Players who already saved a setting keep it; only new settings files get the new default.
- `tests/smoke_footsteps.gd` checks the new default.
- Docs: `docs/design/options-and-sound.md` and `docs/roadmap/m6-options-and-sound.md` record the decision.
