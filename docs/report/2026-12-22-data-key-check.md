# A key used twice in a JSON file fails CI (2026-12-22)

Question 2200, decided by Block (2026-12-22: "all three, small PRs each"), from the outside review check (`docs/report/2026-12-22-outside-review-check.md`).

- Godot's JSON reader keeps the last of two equal keys in one object without a word, and `data/items.json`, `recipes.json` and `materials.json` key their entries by id.
  Two branches that add the same id in different places both merge without a conflict, and one entry silently replaced the other.
- `.github/scripts/data_keys.py` reads every JSON file git tracks (36 today: `data/`, `assets/models/`, the motion pack and the local AI settings) with a reader that refuses a key used twice in one object or a file that doesn't parse.
- The smoke test workflow's `changes` job runs it on every pull request, docs-only ones too, and on every push to main; it takes under a second and needs no Godot.
- Today's files have no key used twice. A test file with `"a"` twice and one cut off mid-value both failed it.
- Run it before pushing a data change: `python3 .github/scripts/data_keys.py` (or name files to check only those).
