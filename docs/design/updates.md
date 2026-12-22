# The Update button (current design)

Part of "Current design" in `CLAUDE.md`. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- Asked for by Kyle (2026-12-22): an Update button on the start screen, so a playtest copy gets Block's newest game without waiting for someone to copy files over.
- The main menu has **Update** between Options and Quit (`StartMenu._update_page`); it reads "Update: a new version is out", "Update: downloading ..." or "Update: ready to install" when there is news (`StartMenu.update_button_text`).
  The Update page says which commit this copy is, whether a newer one is out (its commit, date and first line), and then:
  - when the new version has another save version, that worlds saved by this copy won't load after the update (they stay on disk), else that the worlds will still load;
  - that everyone in a co-op game needs the same version;
  - buttons: Download update, then Restart and install, Check again and Back; the download's megabytes count up on the page.
- `GameUpdate` (pure helpers) says which kind of copy this is (`current_mode`):
  - "source": the project files run by Godot from a playtest folder whose launcher (`tools/playtest/play_game.bat`) passed `-- --launcher=PATH`.
    The check asks GitHub's API for main's newest commit and reads that commit's `SaveSystem.VERSION` from `raw.githubusercontent.com`; the download is GitHub's zip of the commit (`codeload.github.com`, no sign-in, the repository is public), saved beside the launcher as `update.zip` (written to `update.zip.part` first and renamed only when whole).
    Restart and install opens the launcher and quits; the launcher waits 3 s, unpacks `update.zip` into `game` (dropping GitHub's top folder), imports and starts the game.
    A new folder with only the launcher in it downloads Godot 4.8 and the newest main the same way.
  - "release": an exported Windows build published with an update link (`scripts/update/build_feed.txt`, empty in the repository).
    The link is a JSON file (`GameUpdate.read_feed`: `commit`, `save_version`, `zip`, `date`, `title`) at an unlisted address; builds go out only when Block chooses, not on every merge (Kyle, 2026-12-22).
    The repository is public, so the link is never committed: only the publishing run writes it into the build. Where builds are kept and who publishes them is question 2150, so no build has a link yet.
    Restart and install writes `user://update/apply_update.bat` (`GameUpdate.apply_script`), which waits for the game's process to close, unpacks the zip over the game's folder and starts it again.
  - "clone": a git clone (a developer's copy, `BuildInfo.commit`): the page says whether main has moved and to `git pull`; it never downloads.
  - "none": anything else (an export without a link, project files without the launcher); the page says it can't update itself.
- Which commit this copy is (`GameUpdate.local_commit`): `scripts/update/build_commit.txt` holds `$Format:%H$` in the repository and is marked `export-subst` in `.gitattributes`, so `git archive` and GitHub's zip downloads write the commit into it; the Windows export writes it before exporting; a clone reads its own `.git` (`BuildInfo`).
- `UpdateCheck` is the node that does the requests (one at a time, an `HTTPRequest` on its own thread, 20 s timeout for checks and none for the download); the start screen checks once by itself when it opens for a copy that can install updates (question 2151), never in a headless run.
- Checks in `tests/smoke_updates.gd` (step `smoke_updates`): the kinds of copy, commits, save versions, the link's answer, the swap script and the Update page, with no network.
