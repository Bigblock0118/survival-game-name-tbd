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
  A draft pull request runs only the quick checks: the `changes` job (a JSON key used twice, question numbers), the lint and the `fast tier` job.
  Its smoke shards, walk and Windows export are skipped until it is marked ready for review, which starts the full run, so run the smoke test locally before marking it ready and watch that run before asking for a merge.
  The draft skip is at job level on purpose: a matrix job skipped whole reports under its unexpanded name, so a draft's required `smoke shard N` and `walk frame times (...)` checks stay "expected" and it never looks tested; keep those checks required in the "Protect main" ruleset.
  The docs-only skip stays at step level, so its jobs report and a docs pull request can merge.
  GitHub judges required checks by the newest run of a commit, cancelled or not: don't push and mark a pull request ready in the same moment, since the two runs race and the cancelled one can be the newer (pull request 734 was refused with "smoke is cancelled, 6 expected"). If it happens, push a new commit or re-run the cancelled run.
- **Some jobs run on Block's PC (Block, 2026-12-24).** While the repository variable `PC_RUNNER` is `on`, the Windows export runs on self-hosted runners in WSL on Block's PC (labels `self-hosted, henrys-rig`), and smoke shards 1 and 3 do too while `PC_SHARDS` is also `on` (unset at first: required checks shouldn't wait behind the PC's queue, and six runners on one PC failed a shard's timing checks); a fork's pull request never does, and shards 2, 4 and 5, the `changes` and `smoke` jobs, the walk and lint always stay on GitHub (the split is the `pc` flag in the shard matrix).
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
- CI also takes the **visual sheet** (`.github/workflows/visual-sheet.yml`, the `visual sheet (not required)` check; asked for by Block, 2026-12-28): `tools/bench/visual_sheet.gd` boots the real game with the game's own renderer on a software Vulkan driver and takes seven pictures (daylight forest, sunset campfire and water, inventory, craft list, tech tree, the HUD with its hint box, a character close-up), joined into `sheet.png` and also kept one by one in the run's `visual-sheet` artifact.
  It runs on a pull request, draft or not, that touches art, scenes, UI, shaders or the scripts that build what is drawn (the workflow's `paths`), and can be started by hand; a drawing file it misses is added to `paths`.
  By hand: `godot --path . --rendering-driver vulkan --resolution 1600x900 -s res://tools/bench/visual_sheet.gd -- --out=DIR` (`xvfb-run` with no screen; `--shots=a,b` for some of them).
  It extends the trailer capture tool (`tests/capture/capture_shots.gd`), so a change to that tool's helpers is tried on the sheet too.

- CI also boots the real game and presses its keys and buttons (`tests/boot_test.gd`, the `boot test` job; asked for by Block, 2026-12-28), about 5 minutes on a ready pull request.
  It has no required check of its own: the `smoke` check fails when it does.
- **The fast tier (Block, 2026-12-28).** `godot --headless --path . -s res://tests/smoke_test.gd -- --fast` makes no world and runs only the steps in `tests/fast_steps.txt`, in under a minute.
  The `fast tier` job runs it on draft pull requests (about 70 s with the checkout and import), the `smoke` check fails when it does, and the push hook in `.githooks/pre-push` runs it instead of the whole suite.
  It catches only part of what the suite does (under a fifth of the checks), so it replaces nothing before a merge.
  A new step counts as slow: add it to the file only when it passes with `--fast` and takes a few seconds at most; `tests/smoke_step_list.gd` fails on a name there that is no step.
- **Only shard 1 and a whole run make the test world twice (Block, 2026-12-28).** The second, single-threaded world shows that the generator is deterministic and takes about a minute; shards 2 to 5 and `--only` runs skip it, and shard 1 reuses it as its first fixture world.
- Two checks in the `changes` job fail a pull request in seconds, drafts included (Block, 2026-12-28).
  `python3 tools/lint/known_traps.py --strict` fails on the traps under "Engine and code" (`get_meta(key, null)`, a typed array from a ternary, `:=` from a Variant, a static function named after a built-in method) in `scripts/`, `tests/` and `tools/`; a line that is meant opts out with `# known_traps:ignore` on it or on the line before.
  `python3 tools/progression/progression_check.py --against origin/main` fails on an item left with no giver or no use that was fine on the base; `tools/progression/allowed_gaps.txt` holds the ones meant to wait.

## The gate and the checks (moved word for word from "Workflow" in `CLAUDE.md`, 2026-12-27, asked for by Block)

These bullets came under "The smoke test is the gate" in `CLAUDE.md`, which keeps a short summary and the rules every session needs (never merge a red check, hold no save version numbers, CI skips drafts, no free items).
They bind every agent exactly as they did there.

  - `.github/workflows/smoke-test.yml` runs it on Godot 4.8 for every pull request, whoever wrote the change.
    A pull request that changes only docs (files under `docs/` and `.md` files at the top level) skips the Godot steps: its jobs pass in seconds so the required checks still report, and the `changes` job runs the question number check (`.github/scripts/question_numbers.py`) in their place (decided by Block, 2026-12-22).
    Every pull request, docs-only or not, also runs `.github/scripts/data_keys.py` in the `changes` job: it fails on a key used twice in one object of any JSON file git tracks, which Godot's reader would drop without a word (two branches adding the same item id merge cleanly; Block, question 2200, 2026-12-22).
    Run it before pushing a data change: `python3 .github/scripts/data_keys.py`.
    The same job runs `.github/scripts/doc_links.py` (chosen by Block on a card, 2026-12-26): it fails on a link from a Markdown file git tracks to a file, folder or heading in the repository that isn't there, so a plan file that is renamed, moved or folded into another takes its links with it.
    Run it before pushing a change that renames, moves or deletes a `.md` file or rewords a heading: `python3 .github/scripts/doc_links.py`; a link that is only an example goes in a code span.
    It also runs `.github/scripts/stale_status.py --fetch` (Block's task T-0128), a report that never fails: it lists lines in `ROADMAP.md`, `STATUS.md` and `docs/roadmap/`, `docs/design/` and `docs/questions/` that call a pull request's work "on branch", a draft or "not built yet" when main's merge history shows it has merged.
    Run it locally with `python3 .github/scripts/stale_status.py` and its tests with `python3 .github/scripts/test_stale_status.py`.
  - The smoke test compares what the seed generates with `tests/golden/generation.txt` (`tests/smoke_gen_fingerprint.gd`; Block, question 2201, 2026-12-22): the file holds a fingerprint of the test world's first 1024 m as generated (blocks by state name, generated entities by id, kind and place) and the `SaveSystem.VERSION` it was taken at.
    A branch that changes generation fails it until it bumps `SaveSystem.VERSION` and writes the file again: `godot --headless --path . -s res://tests/smoke_test.gd -- --only=smoke_gen_fingerprint --write-generation-golden`.
    Any other save version bump writes the file again the same way (only its version line changes); when two branches both change it, merge main and write it again rather than picking a side.
    **Hold no save version numbers (decided by Block, question 4600, 2026-12-24).** `const VERSION := N` in `scripts/save/save_system.gd` is a bare number: a branch writes main's next number in its last merge of main before it is marked ready, and says why in its pull request description, never in a shared list or beside the number (the old history is in `docs/design/save-versions.md`).
    Two branches that write the same next number merge without a conflict, so CI's `changes` job checks it instead (`.github/scripts/save_version.py`): a pull request that raises the version must raise it to exactly one above main's, and one whose number main has reached since fails until it merges main and takes the next.
    A pull request that was already green when the other merged isn't tested again by itself: before merging one that bumps the version, check that main's number hasn't moved since its last run.
    New block states and data that generation doesn't use leave it alone; it fails only on Linux, since other platforms' maths may differ in the last digit (there it prints a note).
    Any other file, `.md` files under `assets/` included, runs every job.
  - The suite is a list of named steps (`_steps()` in `tests/smoke_test.gd`) after a shared setup (world, meshes, authority, test site).
    `-- --only=NAME,NAME` runs just those steps after the setup, for checking one system locally (never in CI).
    `-- --fast` is the fast tier (above), with no world.
    A run prints each step's time as `[step NAME: S s]`.
    CI runs it as 5 parallel shards (`-- --shard=I/5`, split at `SHARD_STARTS`), each must pass on its own, and the `smoke` job passes only when all shards do.
    The "Protect main" ruleset names `smoke shard 1` to `4`; shard 5 is enforced through the required `smoke` check, which fails when any shard does.
    A new top-level check is a new file, not a new row (Block, 2026-12-24, to stop the open pull requests that each add a row conflicting in `_steps()`): a `tests/smoke_NAME.gd` with `static func run(t)` that `tests/smoke_test.gd` doesn't name is found and runs as the step `smoke_NAME` (`tests/step_finder.gd`).
    A found step runs at the end of the shard a fixed hash of its name gives (`shard_of`), with the other found steps of that shard in name order; it finds its own test site (`t._find_flat_site(x, z)`), since it gets only `t`.
    Leave `_steps()` and `SHARD_STARTS` as they are unless rebalancing; naming a found file in a row (when rebalancing) stops it being found, so it never runs twice.
    `tests/smoke_step_list.gd` (itself a found step) checks that the shards together run exactly the full run's steps, each once, and fails on a `tests/smoke_*.gd` file no row names whose `run` takes more than `t` (it would never run).
    A step must not rely on state left by an earlier step that may be in another shard.
    Run a new step alone with `--only` before pushing: it must pass that way, setting up what it needs itself (the test player starts every run standing on the main test site; six older steps passed only after their neighbours until the 2026-12-21 bug check).
    When the shards drift out of balance, move the `SHARD_STARTS` names by the printed step times; to change the shard count, change `SHARD_STARTS` and the workflow matrix together.
    Every script error during a run (a test file that doesn't parse, a call on null) is caught by the smoke test's `ScriptErrors` logger and fails the step it happened in, since a script error only stops the function it is in and would otherwise skip checks silently.
    The logger also catches an engine error raised by a call from game code under `scripts/` (a missing `get_meta` key, a bad argument to a built-in, a game `push_error`), which the game survives but shows in the debugger; a check that triggers one on purpose takes it with `script_errors.take()` and checks it.
    The boot test uses the same logger and fails on any of these while playing.
    Both tests end by dropping what the game caches in `Engine` metadata (`tests/exit_cleanup.gd`), so a run's log ends at its summary instead of thousands of engine errors about freed materials; an error printed after the summary now is a real one.
    The smoke test also refuses a question number used twice in `docs/questions/` (`tests/smoke_question_numbers.gd`).
  - CI also runs `tests/walk_test.gd` (the `walk` job; asked for by Block, 2026-12-21): it boots the real game on High, sprints into land not made yet and fails on any frame over 300 ms, or more than a few over 100 ms, printing each frame over 100 ms with its biggest parts and the parts' worst frames (`FrameTimes`) to name the culprit.
    Work that can land in one frame while playing (new land, columns filling, regions joining) keeps that check green; run it locally after such a change.
    Its second run on Low with 2 threads, and how to run that locally: `.claude/rules/ci.md`.
  - CI also lints the GDScript a pull request changes (`.github/workflows/lint.yml`, the `gdlint (changed files)` check; asked for by Block, 2026-12-22): GDScript Toolkit's `gdlint` 4.8 with the settings in `tools/lint/gdlintrc`, run by `tools/lint/gdlint_changed.py`.
    Run it before pushing with `pip install gdtoolkit==4.8.0` and `python3 tools/lint/gdlint_changed.py` (against `origin/main`); `--all` lists every problem already on main.
    What fails it, how a line opts out and why `gdformat` is not run: `.claude/rules/ci.md`.
  - CI also builds the game for Windows (`.github/workflows/export-windows.yml`, preset "Windows Desktop" in `export_presets.cfg`; Block, 2026-12-21, question 1616) and keeps it as the `StoneAndEmbers-windows` artifact.
    A new data file that the game reads with `FileAccess` (not `load()`) must be a `.json` or `.txt` file, or the preset's `include_filter` must name it, or it is missing from the build; a new top-level folder of tests, tools or docs goes in the preset's `exclude_filter`.
    The build is made on Linux and CI checks only the exported files; Block ran it on his Windows PC on 2026-12-22 and it starts and plays (question 1720, `docs/roadmap/hardware-targets.md`).
    macOS and Linux builds wait for Block's go-ahead.
  - **The weekly playtest is played from a tagged build (asked for by Block, 2026-12-24; `docs/playtest/README.md`).**
    Pushing a tag named `playtest-YYYY-MM-DD` on a commit on `main` runs `.github/workflows/playtest-release.yml`, which exports the Windows build with the same checks as above and publishes it as a GitHub prerelease (public, like the repository; no update link, so the Update button ignores it).
    The check sheet in `docs/playtest/README.md` says what to look at; after a playtest, file its results in `docs/playtest/results/` and update each priority's `Played` line in `STATUS.md` to the tag, date and result, so the page shows what has actually been played.
    `python3 tools/playtest/change_notes.py` lists what merged to main since the last playtest tag (or `--since` a day, tag or commit), sorted by the system whose design file each pull request changed, with save version changes, report files and new questions, for that playtest's check sheet (chosen by Block on a card, 2026-12-26).
    The normal export on pull requests and `main` is unchanged.
