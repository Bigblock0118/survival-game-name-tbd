# Options: graphics apply when you're done (2026-12-22)

Asked for by Kyle: settings should apply once you're done changing them, not on every click or slider step.

- Graphics options in Esc → Options... (and the start menu's Options) are staged while you change them: the menu shows the new values, and a note says they are waiting.
- They take effect, once, when you press the new Apply button or leave Options (Back or Esc), and only then are they saved to the settings file.
- Sound, accessibility and gameplay options still change at once.
- `GameSettings.stage`, `shown_value`, `has_staged`, `staged_keys`, `apply_staged`, `discard_staged`; `OptionsPanel.apply_pending`.
- Smoke checks in `tests/smoke_options_sound.gd`: a preset and slider steps only stage, a sound slider still changes at once, Apply applies with one signal, leaving Options applies what waits.
