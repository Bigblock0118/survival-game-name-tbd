# Lint cleanup: the 70 problems gdlint found on main (2026-12-22)

Block chose to fix them in one small branch (question 1931, answer (a)).
Branch `claude/project-thread-0jcu58-lint-fixes`, stacked on the lint check (PR 435).
`python3 tools/lint/gdlint_changed.py --all` now finds 0 problems in 531 files (7 still can't be parsed by gdtoolkit).

- **19 unused variables** removed: a value read and never used, with no side effects (`entity_views`, `tree_models`, `feedback`, `map_canvas`, `basins`, `camps`, `dams`, `gen_placement` and eight in tests).
  The one with a side effect, `smoke_animal_ai2`'s `var fid := a.entities.add(fox)`, keeps the call and drops only the name.
  In the setup's generated entity check (`smoke_test.gd`) an unused position and the comment about camps sitting off their column went: the check never looked at columns, though its message says "ids from their chunk column".
- **6 thrown-away expressions**: five `a.remove_meta(...) if a.has_meta(...) else null` lines in `smoke_review_answers.gd` are plain `if`s now, and the boot test's bare `Benchmark.SWEEP_SECONDS` (a check that the constant exists) is an `_expect` that it is above 0.
- **3 checks that compared a value with itself**:
  - `smoke_mills` and `smoke_power` "parts are built once and shared": called `part_mesh` twice and compared, which only failed if the cache broke; they now keep the first mesh and check the second call gives the same object (`is_same`) and that it isn't null.
  - `smoke_wind` "Natural gives the clock's own weather back": compared `Weather.at(fine_h)` with itself, so it could never fail; it now compares with the weather at that hour kept before any weather was held.
- **1 member name**: `ItemUses._HEADING` (a static RegEx, not a constant) is `_heading`.
- **36 local names** (`R`, `L`, `H`, `W`, `P`, `P2`, `VOX`, `pid_`, `bi_`, `si_`) were house habits, not slips: `tools/lint/gdlintrc` now allows UPPER_CASE locals that stand for a constant or size, and a trailing underscore.
- **5 double loads** were the smoke test's step table loading one test file in two steps; `load()` is cached, so `duplicated-load` is off rather than editing the table every branch adds rows to.
- Nothing plays differently.
  Smoke test and boot test run locally on Godot 4.8 (see the pull request).
