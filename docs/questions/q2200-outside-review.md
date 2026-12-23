# Questions 2200 to 2203

Raised by checking an outside review of the repository against main (pasted by Block, 2026-12-22; report `docs/report/2026-12-22-outside-review-check.md`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

2200. **Refuse a data key used twice?** Items, recipes and materials are keyed by id in one JSON object each, and Godot's JSON reader keeps the last of two equal keys without a word.
      Two branches that add the same id in different places of `data/items.json` both merge cleanly, and one entry silently replaces the other; there are none today.
      Options: (a) **a check that reads every `data/*.json` with a strict reader and fails on a key used twice in one object, run in CI for every pull request, data-only ones too** (recommended: a few lines, no game change); (b) leave it to review.
      **Answered by Block (2026-12-22, on a card: "all three, small PRs each"): (a).** Built as `.github/scripts/data_keys.py`, run by the `changes` job on every pull request.

2201. **Notice when world generation changes?** Saves keep generated entities as changes against what the seed makes, so a branch that changes generation without bumping `SaveSystem.VERSION` makes old saves load wrong, and nothing checks for it.
      Options: (a) **a smoke step that hashes a fixed seed's start area (blocks and generated entities) and compares it with a file in `tests/golden/` holding the hash and the save version it was taken at; when generation changes it fails until the branch bumps the version and writes the new hash with a flag, as `smoke_target_hints` does** (recommended); (b) leave it to the "Leave alone" rule.
      **Answered by Block (2026-12-22, on a card: "all three, small PRs each"): (a).** Built as `tests/smoke_gen_fingerprint.gd` and `tests/golden/generation.txt` (branch `claude/gen-fingerprint`, report `docs/report/2026-12-22-generation-fingerprint.md`).
      It is a check for developers, not a message to players: a player's save from another version is already refused with a message (question 734).

2202. **Split more out of `main.gd`?** It is 1,201 lines; the crosshair box already went to `scripts/ui/target_hints/`.
      What still grows is starting a world (`_start_world`, about 150 lines) and the co-op wiring (`_start_net` and its callbacks, about 140); `main.gd` was changed by 12 of the 135 pull requests merged since 2026-12-21 03:00 UTC, and three open pull requests touch it (first written as "24 of about 300 merges", a miscount; corrected 2026-12-22).
      Options: (a) **move those two into helpers, behaviour unchanged, after pull requests 468, 471 and 477 merge** (recommended); (b) leave it until it causes conflicts.
      **Answered by Block (2026-12-22, on a card: "all three, small PRs each"): (a), after pull requests 468, 471 and 477 merge.**
      Partly built: world start is in `WorldStart` (`scripts/core/world_start.gd`; first draft on main, pull request 514, after 471 and 477 merged).
      Next: the co-op wiring, once pull request 468 has merged or closed.

2203. **Check script size or which scripts lean on which in CI?** The outside review's follow-up (pasted by Block, 2026-12-22) asked for CI checks that stop the architecture drifting back: duplicate data ids, missing data, save compatibility changed by accident, scripts taking on too much, and new circular dependencies.
      The first three are covered (questions 2200 and 2201, and `GameData`'s validation at startup); nothing checks the size of the shared scripts or their dependencies.
      GDScript names every `class_name` everywhere, so there is no import list to read: a dependency check would be a guess from the text.
      In the two days to 2026-12-22 `game_authority.gd` grew from 1,045 to 1,109 lines; `main.gd` went from 1,607 to 1,201, because the crosshair box was split out of it.
      Options: (a) the lint job prints a warning, without failing, when a pull request leaves `main.gd`, `game_authority.gd` or `entity_views.gd` longer than a line count kept in `tools/lint/`; (b) the same, but failing unless the pull request says why; (c) **leave it to the rules in `CLAUDE.md` and the reviews** (recommended: a warning in a green check is rarely read, and a failing one would block ordinary small edits).
      **Answered by Block (2026-12-22, on a card): (c), leave it to the rules in `CLAUDE.md` and the reviews; no size check in CI.**
