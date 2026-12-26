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
- After saving: Block's line in the heading font and accent colour, then "Not sent yet. Block and Kyle only see this report once you send it to them." in orange, the two ways to send it, the report's and screenshot's file names and the folder they are in, written from `%APPDATA%` or `~` so no account name shows in a picture of the page (`BugReportPanel.short_path`), and Open GitHub issue, Copy report, Open folder and Done (Block, 2026-12-24: "make it easier to send and clear to the tester that they need to send them").
- Every wrapping label on the panel has a width of its own (540 pixels): one without wraps a letter a line, and the saved line once made the thanks page 2,500 pixels tall, centred with Block's line and the buttons off the screen (Kyle's first report, 2026-12-24).
- The screenshot is taken one frame after the pause menu is hidden, so the picture shows the game, not the menu (`RenderingServer.frame_post_draw`); headless runs take none.
  Players' name tags and what they do under them, the chat box, the HUD's messages and the "paused by" note are hidden for that frame and shown again after (decided by Block, 2026-12-25; `ShotPrivacy`: a node is marked with `ShotPrivacy.mark` and `HUD.open_bug_report` hides the marked ones that are showing), since they can hold players' names, the host's address or a chat line.
- Esc or Back closes it and brings back the pause menu (or the start screen's main page).

## The report (`BugReport`, `scripts/core/bug_report.gd`)

- Saved as `bug_<date>_<time>.txt` (and `.png`) in `user://bug_reports/`; a second report in the same second gets `_2`.
  A screenshot wider than 2560 pixels is halved until it fits.
- It holds: what the player wrote (up to 4000 characters), the commit (`BuildInfo.commit`), save version, Godot version, system name and thread count, graphics card, where (playing or start screen), alone / hosting / joined, world seed, game time, block position, held item, quality preset, one life only, frames a second, every option as the Options menu shows it, units and HUD size, and the last 60 lines of the game's log (`user://logs/godot.log`).
- It never holds the world's name (the player chose it), players' names, an account, the PC's id or a network address.
- `BugReport.scrub` runs over the whole report, what the player typed and the log lines too, and marks what it takes out: IPv4 and IPv6 addresses (`<address>`), email addresses (`<email>`), the user folder, the game's folder and home folders (`<folder>`), the user's name inside any `C:\Users\...`, `/home/...` or `/Users/...` path, the PC's user and computer names from the environment and the players' names (`<name>`), and every link except GitHub's and Godot's (`<link>`, since an unlisted download link is private).
  A name shorter than three letters is left alone, so it can't wipe out common words.
- Nothing leaves the PC by itself.
  Open GitHub issue puts the whole report on the clipboard and opens the repository's new issue page in the browser with the title scrubbed like the report (players' names too) and a body that says to paste the report there and drag the screenshot in (`BugReport.open_url`, kept short so any browser takes it, since the report itself would make a link of thousands of characters); the player pastes, checks and submits it themselves.
  With no browser or clipboard the panel says to send the files from Open folder instead.
  Copy report puts the whole report on the clipboard to paste into a message.
  `BugReport.issue_url` (the report filled into the link, cut to 7000 characters) is still there for `copy_issue_link`, though no button uses it now.

## Co-op

- Each player's report is their own and is saved on their own PC; nothing goes through the authority or the network, so there is no `request_*` and nothing to forward.
- A client's report says "co-op, joined a host"; the host's says how many joined.

## Tests

- `tests/smoke_bug_report.gd`: scrubbing (addresses, emails, paths, names, links kept or taken), the report's contents, saving with and without a screenshot, the issue link's length and scrubbed title, the panel's thanks line word for word, the thanks page fitting a small screen, its "not sent yet" line, the short link Open GitHub issue opens, the files it names, and the Esc menu button.
