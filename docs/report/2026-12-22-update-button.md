# Update button (2026-12-22)

Asked for by Kyle: "can we make an update button on the game?"
Design: `docs/design/updates.md`; plan: `docs/roadmap/hardware-targets.md`; open questions 2150 to 2152.

- The start screen's main menu has Update. A copy run from its project files through the new playtest launcher (`tools/playtest/play_game.bat`) checks GitHub for a newer main, says whether old worlds will still load and that co-op needs the same version, downloads GitHub's zip of it, and installs it when it restarts.
- A git clone is only told whether main has moved and to `git pull`.
- Exported builds update from an unlisted link written into a build only when Block publishes it (Kyle's choice); the publishing side waits on Block (question 2150), so exported builds say they can't update themselves for now.
- The Windows export writes its commit into `scripts/update/build_commit.txt`; `git archive` and GitHub's zips fill it in by `export-subst`.
- No save version change.
- Tests: new smoke step `smoke_updates` (no network); tried on Kyle's PC (Windows, 2026-12-22), where a test copy updated itself to main through the launcher in about a minute.
