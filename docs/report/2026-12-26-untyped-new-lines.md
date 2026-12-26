# Untyped declarations on added lines (2026-12-26)

Asked for by Block, 2026-12-26 (row 33 of the 2026-12-24 review: turn on Godot's untyped-code warning).

- Godot's `UNTYPED_DECLARATION` warning is off by default.
  Counted on main (a810ae36): 27,047 untyped declarations in 754 files, so turning it on for the project would bury every branch, and adding the types in one pass would conflict with every open pull request.
- `tools/lint/untyped_new_lines.py` asks Godot for the warning on the `.gd` files a branch changes and keeps only the lines the branch adds.
  `project.godot` is not changed, so the editor and the game's log stay as they are.
- Godot 4.8 prints the warning only when it is turned into an error, so the tool writes a temporary `override.cfg` (git-ignored, put back afterwards) and runs `godot --headless --check-only -s res://FILE` per file (about 0.2 s each, no import needed).
- CI: the `untyped declarations (new lines)` job in `.github/workflows/lint.yml` writes a note on each line.
  It never fails and is not a required check; `--strict` would make it fail.
- Checked on a scratch commit: an untyped parameter, return and `var` were flagged, a `var x := y` was not.
