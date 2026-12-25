# Questions 4600 to 4609: fewer merge conflicts between parallel branches

Raised by Block (2026-12-24): many conflicts and some doubled work came from branches started on old copies, or on top of other unmerged branches (`docs/report/2026-12-24-stale-clones.md`).
The start-of-session, test-what-will-merge and conflict-free merge rules in `CLAUDE.md` are decided by Block in the same pull request; this file holds what is left open.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

4600. **How should open branches share save version numbers?**
      Today a branch that changes generation or the save format picks a number above main and above every number "held by other open pull requests", and writes the whole history into the one line `const VERSION := ...` in `scripts/save/save_system.gd`.
      On 2026-12-24, 12 open pull requests changed that line or `tests/golden/generation.txt`, so each pair of them conflicts there, and every merge to main renumbers the rest.
      Options: (a) hold no numbers: a branch writes main's next number only in its last merge of `origin/main` before it is marked ready, and the one that merges later takes the next number again; (b) (a), and also move the history out of the code line into its own file, one line per version (`docs/design/save-versions.md`), so the `VERSION` line is a bare number and two branches' history lines merge cleanly; (c) keep it as it is.
      Recommended: (b), since the history line is where most of these conflicts land; the change to `save_system.gd` is one line and needs Block's or Kyle's yes, as `SaveSystem` is on the "Leave alone" list.
      **Answered by Block (2026-12-24, on a card): (b), no held numbers, and the history in its own file.** Built in the same pull request as this line: `const VERSION := N` is a bare number, the history up to 85 is in `docs/design/save-versions.md`, and CI's `changes` job checks that a bump is exactly one above main's (`.github/scripts/save_version.py`), since two branches writing the same next number now merge without a conflict.
      One thing differs from the option's wording: later bumps add no line to the history file, because two branches adding a line at the same place would conflict again; a branch says why in its own report file and pull request.
