# Bug reports

Asked for by Block (2026-12-23): players can report a bug from the game, and after a report is saved the game says "If Agent showed up this wouldn't have happened." (a playtest joke, worded exactly as Block gave it; `BugReport.THANKS`).

## Where players find it

- **F8** anywhere in play, and **Esc → Report a bug...** under Options... in the pause menu (`HUD.open_bug_report`).
  F8 closes any open panel and opens the pause menu first, so the world pauses the same way.
- **Report a bug** on the start screen's main page (page "bug" in `StartMenu`), with no screenshot.
- The F1 controls list and the field guide page "Reporting a bug" (Getting started) say where it is.

## The panel (`BugReportPanel`, `scripts/ui/bug_report_panel.gd`)

- Leather panel like Options (`HUD.panel_style`, `UiStyle` colours), centred.
- First page: a note saying what a report holds and that it stays on the PC, a text box, "Add a screenshot of the game" (ticked; hidden with no picture), Back and Save report.
- After saving: Block's line in the heading font and accent colour, the saved file's name, Open folder, Copy GitHub issue link and Done.
- The screenshot is taken one frame after the pause menu is hidden, so the picture shows the game, not the menu (`RenderingServer.frame_post_draw`); headless runs take none.
- Esc or Back closes it and brings back the pause menu (or the start screen's main page).

## The report (`BugReport`, `scripts/core/bug_report.gd`)

- Saved as `bug_<date>_<time>.txt` (and `.png`) in `user://bug_reports/`; a second report in the same second gets `_2`.
  A screenshot wider than 2560 pixels is halved until it fits.
- It holds: what the player wrote (up to 4000 characters), the commit (`BuildInfo.commit`), save version, Godot version, system name and thread count, graphics card, where (playing or start screen), alone / hosting / joined, world seed, game time, block position, held item, quality preset, one life only, frames a second, every option as the Options menu shows it, units and HUD size, and the last 60 lines of the game's log (`user://logs/godot.log`).
- It never holds the world's name (the player chose it), players' names, an account, the PC's id or a network address.
- `BugReport.scrub` runs over the whole report, what the player typed and the log lines too, and marks what it takes out: IPv4 and IPv6 addresses (`<address>`), email addresses (`<email>`), the user folder, the game's folder and home folders (`<folder>`), the user's name inside any `C:\Users\...`, `/home/...` or `/Users/...` path, the PC's user and computer names from the environment and the players' names (`<name>`), and every link except GitHub's and Godot's (`<link>`, since an unlisted download link is private).
  A name shorter than three letters is left alone, so it can't wipe out common words.
- Nothing leaves the PC by itself.
  Copy GitHub issue link puts a link to the repository's new issue page on the clipboard, with the title and report filled in and cut to 7000 characters (with a note saying the whole report and the screenshot are in the folder); the player opens it, checks it and submits it themselves.

## Co-op

- Each player's report is their own and is saved on their own PC; nothing goes through the authority or the network, so there is no `request_*` and nothing to forward.
- A client's report says "co-op, joined a host"; the host's says how many joined.

## Tests

- `tests/smoke_bug_report.gd`: scrubbing (addresses, emails, paths, names, links kept or taken), the report's contents, saving with and without a screenshot, the issue link's length and scrubbed title, the panel's thanks line word for word, and the Esc menu button.
