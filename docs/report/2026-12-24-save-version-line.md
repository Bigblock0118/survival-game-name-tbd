# The save version line (2026-12-24)

Asked for by Block (question 4600, answer (b)), from the project review of 2026-12-24.

`const VERSION` in `scripts/save/save_system.gd` carried its whole history in a comment on the same line: 9,548 characters on one line.
Every pull request that changed the save format or what the seed generates had to edit that line, so any two of them conflicted, and each also wrote which numbers the other open pull requests were "holding".
On 2026-12-24, 11 open pull requests edited it and four claimed the same number.

What changed:

- The line is a bare number, `const VERSION := 85`, with the rule in the comment above it. The save version itself is unchanged, so saves are untouched.
- The history up to 85 moved word for word to `docs/design/save-versions.md`, one line per version.
- A branch holds no number: it writes main's next number in its last merge of main before it is marked ready, and says why in its own report file and pull request.
- Two branches that write the same next number now merge without a conflict, so CI's `changes` job checks what the conflict used to (`.github/scripts/save_version.py`): a pull request that raises the version must raise it to exactly one above main's.
  One that was green before the other merged is not tested again by itself; whoever merges a pull request that bumps the version checks that main's number hasn't moved since its last run.

Open pull requests that still edit the old long line conflict with this once: they take main's file and write the next number.

Tested: the smoke steps that read the version (`smoke_updates`, `smoke_gen_fingerprint`, `test_save_load`, `smoke_start_menu`) pass alone, and the check's cases (no bump, a bump by one, a number main already has, a jump of two, a changed comment with the same number) were run by hand.
