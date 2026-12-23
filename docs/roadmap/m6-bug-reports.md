# M6: bug reports from the game

Part of the plan in `ROADMAP.md`. Record decisions, status and partly built work for this part of the plan here.

## Status

- First draft on branch `claude/project-thread-qwcfsy` (draft pull request 562); next step: Block's answers to questions 3241 and 3242 (F8).

## Plan

- **Asked for by Block (2026-12-23):** "add a bug report option, and after submitting a bug report have text that says 'If Agent showed up this wouldn't have happened.'"
  The line is shown exactly as Block wrote it.
- Nothing private goes in a report and nothing leaves the PC by itself (Kyle's rule for the public repository, 2026-12-22, applied here).
- The first draft's choices, open until Block answers them (questions 3241 and 3242, `docs/questions/q3240-bug-reports.md`):
  - A report is a text file and screenshot in the game's user folder, with Open folder and Copy GitHub issue link buttons (decided by Block, question 3240, 2026-12-23).
  - It holds what the player wrote, the build, settings, where they are and the last 60 log lines (question 3241).
  - It opens from Esc → Report a bug... and from the start screen (decided by Block, 2026-12-23: "start screen, and esc menu should have the option"), and with F8 too, which is still open (question 3242).
- Design: `docs/design/bug-reports.md`.
