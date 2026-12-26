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
    The link is a JSON file (`GameUpdate.read_feed`: `commit`, `save_version`, `zip`, `date`, `title`, and an optional `sha256`) at an unlisted address; builds go out only when Block chooses, not on every merge (Kyle, 2026-12-22).
    The repository is public, so the link is never committed: only the publishing run writes it into the build. Block chose a hand-started "Publish build" workflow and a storage bucket (question 2150, 2026-12-23); it isn't built yet, so no build has a link yet.
    When the link has a `sha256` (64 hex characters of the zip's SHA-256), the finished download is hashed on a thread of its own before it is renamed from `.part`; a mismatch deletes it and the page says it didn't match its checksum, so a damaged or swapped zip is never unpacked.
    A link whose `sha256` isn't 64 hex characters is refused rather than read as having none; a link with no `sha256`, and GitHub's own zip for a source copy, install as before (Block, 2026-12-24, review row 31).
    Restart and install writes `user://update/apply_update.bat` (`GameUpdate.apply_script`), which waits for the game's process to close, unpacks the zip over the game's folder and starts it again.
  - "clone": a git clone, a developer's copy (`BuildInfo.commit`); the button is for the developers' own use (Block, 2026-12-23).
    On `main` the page offers **Pull update**: `git pull --ff-only --quiet origin main` on a thread of its own (`GameUpdate.pull_clone`), so local commits or edits that clash are left alone and the page shows what git said.
    Git is looked for on the PATH, then in Git for Windows' usual folders, then in GitHub Desktop's own copy (`GameUpdate.git_candidates`).
    Then **Restart and install** writes `user://update/restart_clone.bat` (`GameUpdate.restart_script`; a shell line elsewhere), which waits for the game to close, imports the new files (`--headless --import`, since a new `class_name` needs it) and starts the game again with the driver and window choices it had (`GameUpdate.restart_args`, never the editor's debugger ones).
    Started from the editor (F5, `EngineDebugger.is_active()`), it pulls but doesn't restart: the page says to run it again from the editor, which imports the new files itself.
    On any other branch, or a detached HEAD, it never moves the clone: the page says main has moved and to switch to main or merge it (question 2440).
  - "none": anything else (an export without a link, project files without the launcher); the main menu leaves the Update button out (`StartMenu.shows_update`; Block, 2026-12-23: developer use only).
- Which commit this copy is (`GameUpdate.local_commit`): `scripts/update/build_commit.txt` holds `$Format:%H$` in the repository and is marked `export-subst` in `.gitattributes`, so `git archive` and GitHub's zip downloads write the commit into it; the Windows export writes it before exporting; a clone reads its own `.git` (`BuildInfo`).
- `UpdateCheck` is the node that does the requests (one at a time, an `HTTPRequest` on its own thread, 20 s timeout for checks and none for the download); the start screen checks once by itself when it opens for a copy that can install updates (question 2151), never in a headless run.
- **How to push an update (for Block; asked for by Kyle, 2026-12-23).**
  - Copies run through the playtest launcher: merging a pull request to `main` is the update. Nothing else to do.
    The next time such a copy's start screen opens it sees the new commit, and its Update button reads "Update: a new version is out".
    So every merge reaches these players, and `main` should stay playable; Block decided they follow `main` (question 2153).
  - When a merge bumps `SaveSystem.VERSION`, the Update page warns the player that worlds saved by their copy won't load after the update (they stay on disk); nothing extra is needed from the merge.
  - Co-op needs every player on the same version, and the page says so.
  - To give someone a copy: send them `tools/playtest/play_game.bat` and have them put it in an empty folder and double-click it.
    It downloads Godot 4.8 and the newest `main` (about 160 MB), imports and starts the game; afterwards they start the game with the same file.
    Windows only: the launcher is a `.bat`.
  - A git clone (Block's and Kyle's own copies): `git pull`; the page only says whether `main` has moved.
  - Exported builds (the CI's `StoneAndEmbers.exe`): not yet. They update only from an unlisted link that a published build carries, and nothing publishes one until the "Publish build" workflow Block chose in question 2150 is built (where builds are kept and who publishes them).
    Once that is chosen, publishing a build means: export it, write its commit into `scripts/update/build_commit.txt` and the link into `scripts/update/build_feed.txt` before exporting, upload the zip, then upload the link's JSON file (`{"commit", "save_version", "zip", "date", "title", "sha256"}`, `GameUpdate.read_feed`; `sha256` is the zip's `sha256sum`, optional but the publishing run should write it) last, so no player sees the link before the zip is there.
    Never commit the link: the repository is public, and the CI artifacts of pull requests can be downloaded by anyone signed in to GitHub.
- A weekly playtest build published as a GitHub prerelease (`.github/workflows/playtest-release.yml`, `docs/playtest/README.md`; Block, 2026-12-24) is not an update feed: `build_feed.txt` stays empty in it, so it is "none" mode and has no Update button; players download the next prerelease by hand.
- Checks in `tests/smoke_updates.gd` (step `smoke_updates`): the kinds of copy, commits, save versions, the link's answer, the swap script and the Update page, with no network.
