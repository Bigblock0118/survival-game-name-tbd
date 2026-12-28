# Release guardrails: cheats switch, save before joining, older saves (2026-12-28)

Asked for by Block, pull request 1169, stacked on pull request 1164.

- Each world has "Allow debug / cheats", off unless ticked, also for worlds made before (`Cheats`).
  Off, F6, Shift+T, V and the Calm Seas prank do nothing, the host refuses a joined player's debug calls and puts back one who flies (`FlightGuard`).
- Joining a co-op game from a world saves it first; if the save fails, you don't join.
- `SaveMigrations`: a chain of per-version upgrade steps, with none yet and no version promised (question 116901).
- `NetSession.PROTOCOL` is 11 (the put-back message and the host's switch).
  No save version change.
