# Questions 1930 to 1931

Raised while adding GDScript Toolkit's `gdlint` to CI (asked for by Block, 2026-12-22; `docs/roadmap/code-structure.md`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

1930. **Should `gdformat` (GDScript Toolkit's formatter) ever be used?** It is not run in CI and no file has been reformatted with it.
      On main (2026-12-22) it would rewrite 326 of the 339 scripts under `scripts/`, mostly wrapping lines over 100 characters, so one reformat would conflict with every open pull request, and a check that only reports would flag nearly every file a branch touches.
      Options: (a) **leave it off** (recommended: the code has its own consistent style, and `gdlint` already catches the mistakes that matter); (b) reformat everything once, on a day with no open pull requests, then make `gdformat --check` a gate; (c) check only new files a branch adds, as advice that never fails.
      **Answered by Block (2026-12-22, on a card): (a), leave it off.**

1931. **Fix the 70 problems `gdlint` finds on main?** *Answered by Block, 2026-12-22: (a), one small cleanup branch fixes them (`docs/roadmap/code-structure.md`).* With the settings in `tools/lint/gdlintrc`, main has 19 unused variables, 6 expressions whose result is thrown away, 5 files loaded twice in one script, 3 things compared with themselves, 36 function variables and 1 member named outside snake_case (`P`, `R`, `pid_`), most of them in `tests/`.
      None fails CI (only new problems do), and `python3 tools/lint/gdlint_changed.py --all` lists them.
      Some may be real slips worth a look (a test that compares a value with itself checks nothing).
      Options: (a) **one small cleanup branch fixes them** (recommended: one or two lines each, and a check that compares a value with itself is a test that can't fail); (b) leave them until someone edits those lines.
