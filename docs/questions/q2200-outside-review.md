# Questions 2200 to 2202

Raised by checking an outside review of the repository against main (pasted by Block, 2026-12-22; report `docs/report/2026-12-22-outside-review-check.md`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

2200. **Refuse a data key used twice?** Items, recipes and materials are keyed by id in one JSON object each, and Godot's JSON reader keeps the last of two equal keys without a word.
      Two branches that add the same id in different places of `data/items.json` both merge cleanly, and one entry silently replaces the other; there are none today.
      Options: (a) **a check that reads every `data/*.json` with a strict reader and fails on a key used twice in one object, run in CI for every pull request, data-only ones too** (recommended: a few lines, no game change); (b) leave it to review.
      **Answered by Block (2026-12-22, on a card: "all three, small PRs each"): (a).** Built as `.github/scripts/data_keys.py`, run by the `changes` job on every pull request.

2201. **Notice when world generation changes?** Saves keep generated entities as changes against what the seed makes, so a branch that changes generation without bumping `SaveSystem.VERSION` makes old saves load wrong, and nothing checks for it.
      Options: (a) **a smoke step that hashes a fixed seed's start area (blocks and generated entities) and compares it with a file in `tests/golden/` holding the hash and the save version it was taken at; when generation changes it fails until the branch bumps the version and writes the new hash with a flag, as `smoke_target_hints` does** (recommended); (b) leave it to the "Leave alone" rule.
      **Answered by Block (2026-12-22, on a card: "all three, small PRs each"): (a).**

2202. **Split more out of `main.gd`?** It is 1,201 lines; the crosshair box already went to `scripts/ui/target_hints/`.
      What still grows is starting a world (`_start_world`, about 150 lines) and the co-op wiring (`_start_net` and its callbacks, about 140); `main.gd` changed in 24 of about 300 merges since 2026-12-20, and three open pull requests touch it.
      Options: (a) **move those two into helpers, behaviour unchanged, after pull requests 468, 471 and 477 merge** (recommended); (b) leave it until it causes conflicts.
      **Answered by Block (2026-12-22, on a card: "all three, small PRs each"): (a), after pull requests 468, 471 and 477 merge.**
