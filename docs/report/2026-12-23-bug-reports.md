# Bug reports (2026-12-23)

Asked for by Block: a bug report option, and after a report is sent the line "If Agent showed up this wouldn't have happened."

- F8, Esc → Report a bug... and the start screen's Report a bug open a leather panel to write in (`BugReportPanel`).
- Save report writes a text file, and a screenshot of the game taken without the menu over it, to `user://bug_reports/` (`BugReport`), then shows Block's line word for word, with Open folder and Copy GitHub issue link.
- The report holds the build, settings, where the player is and the last 60 log lines; addresses, emails, folders, user and computer names, players' names and unknown links are taken out of all of it.
- Nothing is sent anywhere by the game.
- Field guide page "Reporting a bug" (Getting started) and an F1 line.
- Smoke step `smoke_bug_report`.
- Open: questions 3240 to 3242.
