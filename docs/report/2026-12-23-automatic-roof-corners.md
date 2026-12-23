# Automatic roof corners (2026-12-23)

Block and Kyle chose automatic hip and valley corners in question 2102.
First draft on branch `codex/automatic-roof-corners` (pull request 640); next, Claude Code review and playtest.

- `Roofs.plan_lay` selects a corner when laying beside a straight roof where a compatible perpendicular row or corner meets it, using the same plan in the preview and authority.
- Opposite-facing parallel rows alone stay straight: the old manual hip-end guess could turn a gable overhang into a hip.
- C still selects pitch, and the former Shift+C corner toggle and hint have been removed.
- Direct wall placement, up-slope extensions, layered coverings, geometry, support, item costs and existing roof states are unchanged.
- No save format or world generation changes.
- `tests/smoke_m5_roof_corners.gd` checks automatic hips and valleys, planning without consumption, exact covering cost, placing from either row, straight gables and wrong-way rows, adjoining corners and gravity.
- Playtest a full hip roof: start its perpendicular row before filling the corners, rather than relying on the old speculative two-corner ridge end.
- Targeted Godot 4.8 smoke (roof corners, roof layers, place ghost, building answers): 164 passed, 0 failed; JSON and question-number checks pass.
