# GDScript lint in CI (2026-12-22)

Asked for by Block: add GDScript Toolkit (`gdlint`/`gdformat`) to CI to catch style and typo bugs early, without turning main red.
Branch `claude/project-thread-0jcu58`.

- New job `gdlint (changed files)` in its own workflow, `.github/workflows/lint.yml`, on every pull request; the smoke shards, walk check and Windows export are untouched.
  It installs `gdtoolkit==4.8.0` and runs `tools/lint/gdlint_changed.py --base HEAD^1` (the merge commit's base) in well under a minute.
- `tools/lint/gdlint_changed.py` lints each `.gd` file the branch adds, changes or renames, and the same file at the base, and fails only on problems the branch adds (counted per file by rule and message, so code that moves doesn't count).
  New problems show as annotations on the pull request's lines and in the job summary.
  `--all` lists every problem in the repository and never fails.
- `tools/lint/gdlintrc` turns off the style rules the code wasn't written to.
  What `gdlint` found on main with its default settings (530 files): 9,563 problems, of them 8,890 lines over 100 characters, 318 members out of gdlint's order, 124 functions with more than 6 returns, 82 unused arguments (mostly signal callbacks), 43 classes with more than 20 public functions, 13 files over 1,000 lines, 13 functions with more than 10 arguments, 3 `elif`/`else` after `return`.
  Left on: unused variables, thrown-away expressions, self-comparisons, double loads, trailing whitespace, mixed tabs and spaces, and the naming rules.
  With those, main has 70 problems (question 1931).
- 7 files can't be parsed by gdtoolkit 4.8.0 though Godot reads them: a one-line lambda with an `if` in its body (`func(): if x: y()`), in `scripts/main.gd`, `scripts/ui/craft_picker.gd`, `scripts/ui/map_panel.gd`, `scripts/world/tall_grass_view.gd` and three tests.
  The check warns and skips such a file; Godot's own parser in the smoke test is still the gate for parse errors.
- `gdformat` isn't run: it would rewrap 326 of 339 game scripts (question 1930).
- Tested locally on a throwaway commit: a new misnamed variable and a new `a == a` failed; lines shifted in a file with old problems, a renamed file, and an edit to an unparseable file passed (the last with a warning).
