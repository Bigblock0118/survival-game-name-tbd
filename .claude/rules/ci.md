---
paths:
  - ".github/**"
  - "tests/**"
  - "tools/lint/**"
  - "export_presets.cfg"
---

# CI: when runs happen, Block's PC, the walk job and the lint

These rules were moved here word for word from "Workflow" in `CLAUDE.md` (decided by Block, 2026-12-24), so a session reads them only when it works on the files they are about.
They bind every agent exactly as they did there, and "Leave alone" in `CLAUDE.md` still covers them.
Claude Code loads this file by itself when a session reads or edits a matching file; other agents, and any session that changes such a file another way, read it first.
The gate itself (the smoke test, never merging a red check, the suite's steps, the Windows export) stays in `CLAUDE.md` under "The smoke test is the gate".

- **CI cancels outdated runs and tests a pull request only once it is ready (Block, 2026-12-24; `docs/roadmap/ci-speed.md`).** A newer push to a pull request cancels that pull request's older runs still going; on `main` only the newest push is tested (a run that has started finishes, and a newer push replaces the one waiting behind it).
  A draft pull request runs only the quick checks: the `changes` job (a JSON key used twice, question numbers) and the lint.
  Its smoke shards, walk and Windows export are skipped until it is marked ready for review, which starts the full run, so run the smoke test locally before marking it ready and watch that run before asking for a merge.
  The draft skip is at job level on purpose: a matrix job skipped whole reports under its unexpanded name, so a draft's required `smoke shard N` and `walk frame times (...)` checks stay "expected" and it never looks tested; keep those checks required in the "Protect main" ruleset.
  The docs-only skip stays at step level, so its jobs report and a docs pull request can merge.
  GitHub judges required checks by the newest run of a commit, cancelled or not: don't push and mark a pull request ready in the same moment, since the two runs race and the cancelled one can be the newer (pull request 734 was refused with "smoke is cancelled, 6 expected"). If it happens, push a new commit or re-run the cancelled run.
- **Some jobs run on Block's PC (Block, 2026-12-24).** While the repository variable `PC_RUNNER` is `on`, the Windows export runs on self-hosted runners in WSL on Block's PC (labels `self-hosted, henrys-rig`), and smoke shards 1 and 3 do too while `PC_SHARDS` is also `on` (unset at first: required checks shouldn't wait behind the PC's queue, and six runners on one PC failed a shard's timing checks); a fork's pull request never does, and shards 2 and 4, the `changes` and `smoke` jobs, the walk and lint always stay on GitHub (the split is the `pc` flag in the shard matrix).
  Set `PC_RUNNER` to `off` when the PC will be off; steps in those jobs must keep working on a plain Ubuntu 24.04 with no preinstalled tools beyond the ones listed in `docs/roadmap/ci-speed.md`.
- CI also runs `tests/walk_test.gd` (the `walk` job; asked for by Block, 2026-12-21): it boots the real game on High, sprints into land not made yet and fails on any frame over 300 ms, or more than a few over 100 ms, printing each frame over 100 ms with its biggest parts and the parts' worst frames (`FrameTimes`) to name the culprit.
  The smoke test never timed whole frames, so freezes of seconds while walking passed it.
  Work that can land in one frame while playing (new land, columns filling, regions joining) keeps that check green; run it locally after such a change.
- The `walk` job runs twice with the same limits (Block, 2026-12-21, question 1617): on High with every thread, and on Low held to 2 threads (`-- --preset=0 --threads=2` under `taskset -c 0,1`), a stand-in for the Minimum hardware tier that catches script work only a slow processor shows.
  `WorkerThreads.limit_processors(n)` is how a test makes the game count fewer threads; the game itself never calls it.
  Run it locally the same way: `taskset -c 0,1 godot --headless --path . -s res://tests/walk_test.gd -- --preset=0 --threads=2`.
- CI also lints the GDScript a pull request changes (`.github/workflows/lint.yml`, the `gdlint (changed files)` check; asked for by Block, 2026-12-22): GDScript Toolkit's `gdlint` 4.8 with the settings in `tools/lint/gdlintrc`, run by `tools/lint/gdlint_changed.py`.
  Only problems a branch adds fail it (unused variables, an expression whose result is thrown away, a thing compared with itself, names that break snake_case, PascalCase or UPPER_CASE); problems already on main never do, and style rules the code doesn't follow (line length, member order, return counts) are off.
  Run it before pushing with `pip install gdtoolkit==4.8.0` and `python3 tools/lint/gdlint_changed.py` (against `origin/main`); `--all` lists every problem already on main.
  A line that is meant can opt out with `# gdlint:ignore = RULE` on it or on the line before.
  gdtoolkit can't parse a few files Godot can (a one-line lambda with an `if` in it): those are reported as warnings and skipped.
  `gdformat` is not run and files are not reformatted with it: it would rewrap 326 of 339 game scripts and conflict with every open pull request (question 1930).
- CI also notes untyped declarations on the lines a pull request adds (the `untyped declarations (new lines)` job in `lint.yml`; the untyped-code warning of the 2026-12-24 review, row 33): `tools/lint/untyped_new_lines.py` asks Godot 4.8 for its `UNTYPED_DECLARATION` warning on each changed `.gd` file and keeps only the ones on added lines.
  It writes a note on each and never fails, and is not a required check; `--strict` makes it exit 1 if Block or Kyle want it to gate.
  The warning stays off in `project.godot`: it would flag about 27,000 spots in 750 files already on main, and adding the types everywhere would conflict with every open branch.
  Godot 4.8 prints these warnings only when they are turned into errors, so the tool uses a temporary, git-ignored `override.cfg` and `godot --headless --check-only`; it needs no import.
  Run it before pushing with `python3 tools/lint/untyped_new_lines.py` (against `origin/main`).
