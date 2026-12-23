# Update button: a developer's clone pulls the newest main (2026-12-23)

Asked for by Block (2026-12-23): "an update button for our use to pull the most recent build from git", for developer use only.

- The Update button from pull request 480 only told a git clone to run `git pull`.
  Now a clone on `main` offers **Pull update** (`git pull --ff-only --quiet origin main`, on its own thread) and then **Restart and install**, which waits for the game to close, imports the new files and starts it again (`GameUpdate.pull_clone`, `restart_script`, `restart_args`; `UpdateCheck`).
- Git is found on the PATH, in Git for Windows' folders or in GitHub Desktop's own copy.
- Run from the editor (F5), it pulls and says to run the game again from the editor.
- A clone on another branch is never moved (question 2440).
- A copy that can't update itself (an export with no update link, project files without the launcher) no longer shows the button (developer use only).
- Nothing has to be published for this: question 2150 (where friends' exported builds are kept) stays open.
- Tested: `smoke_updates` (new checks for the branch, finding git, the restart arguments and scripts, the hidden button and the clone's pages), and a real pull of a clone three merges behind `origin/main` through `GameUpdate.pull_clone` (it fast-forwarded to `main`'s head).
  Not yet run on Windows: the restart script is the same shape as the exported build's swap script.
