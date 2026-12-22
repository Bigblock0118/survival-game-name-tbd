# C's setting shown, level ends always beams (2026-12-22)

Block answered question 2104 (a) on a card: keep C, show its current setting for the held item in the right-click line, and let a level end always make a beam whatever pitch is fixed.

- The right-click line now ends with what C is set to for the held item: "(C: middle)" or "(C: flush)" for panels, doors and shutters, "(C: level beam)" or "(C: rafter 1:1)" for a hewn beam, "(C: pitch automatic)" for a rafter pole, "(C: 1:1 pitch)" for a roof covering (with "hip or valley corner (Shift+C)" when that is on), "(C: fitted)" or "(C: loose)" for rubble, "(C: brick wall)" or "(C: hearth)" for bricks, and the paint mark for paint.
  New helper `CKeyHints` (`scripts/ui/target_hints/c_key_hints.gd`), read through `Player.c_settings()` and `HintCtx.c_settings`, added in `RmbHints.action`.
- A two-click beam or rafter run whose end is level with its start is a level beam even with a pitch fixed by C (`Beams.plan_to`); the pitch counts only when the end is higher.
  Pressing C to a pitch now says so too.
- Field guide: the beams paragraph says both.
- Tests: `smoke_place_ghost` checks the panel's line ends with "(C: flush)", the one-click beam's with "(C: level beam)", the setting texts, and a level end with the pitch fixed at 1:1 planning a 3-block beam.
  `smoke_place_ghost` and `test_beams` pass alone (101 passed, 0 failed); the boot test passes.
