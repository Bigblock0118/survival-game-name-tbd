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
    It installs only the signed update of a playtest build Block published (Block, 2026-12-26, "Only builds you publish"), never a single merge to `main`.
    The check reads `GameUpdate.SIGNED_FEED`, the `update.json` on the rolling release `game-update`, and keeps it only when its signature matches the game's update key (`GameUpdate.read_signed_feed`, see "Signed updates" below); the zip it names is that build's project files, saved beside the launcher as `update.zip` (written to `update.zip.part` first, its SHA-256 checked against the signed one, and renamed only when it matches).
    Restart and install opens the launcher and quits; the launcher waits 3 s, unpacks `update.zip` into `game` (dropping the zip's one top folder), imports and starts the game.
    A new folder with only the launcher in it downloads Godot 4.8, checks it against Godot's published SHA-512 (in the launcher, from Godot's `SHA512-SUMS.txt`), and takes its first copy of the game from the same signed update, checked by PowerShell from the end of the launcher with the same key.
  - "release": an exported Windows build published with an update link (`scripts/update/build_feed.txt`, empty in the repository).
    The link is a signed JSON file (`GameUpdate.read_signed_feed`, kind `windows`) at an unlisted address; builds go out only when Block chooses, not on every merge (Kyle, 2026-12-22).
    The repository is public, so the link is never committed: only the publishing run writes it into the build. Block chose a hand-started "Publish build" workflow and a storage bucket (question 2150, 2026-12-23); it isn't built yet, so no build has a link yet.
    The finished download is hashed on a thread of its own before it is renamed from `.part`, against the `sha256` inside what was signed; a mismatch deletes it and the page says it didn't match its checksum, so a damaged or swapped zip is never unpacked.
    A link that isn't signed with the game's key, is of the other kind or has no `sha256` is refused (since pull request 894; before it a `sha256` was optional, Block, 2026-12-24, review row 31).
    Restart and install writes `user://update/apply_update.bat` (`GameUpdate.apply_script`), which waits for the game's process to close, unpacks the zip over the game's folder and starts it again.
  - "clone": a git clone, a developer's copy (`BuildInfo.commit`); the button is for the developers' own use (Block, 2026-12-23).
    On `main` the page offers **Pull update**: `git pull --ff-only --quiet origin main` on a thread of its own (`GameUpdate.pull_clone`), so local commits or edits that clash are left alone and the page shows what git said.
    Git is looked for on the PATH, then in Git for Windows' usual folders, then in GitHub Desktop's own copy (`GameUpdate.git_candidates`).
    Then **Restart and install** writes `user://update/restart_clone.bat` (`GameUpdate.restart_script`; a shell line elsewhere), which waits for the game to close, imports the new files (`--headless --import`, since a new `class_name` needs it) and starts the game again with the driver and window choices it had (`GameUpdate.restart_args`, never the editor's debugger ones).
    Started from the editor (F5, `EngineDebugger.is_active()`), it pulls but doesn't restart: the page says to run it again from the editor, which imports the new files itself.
    On any other branch, or a detached HEAD, it never moves the clone: the page says main has moved and to switch to main or merge it (question 2440).
  - "none": anything else (an export without a link, project files without the launcher); the main menu leaves the Update button out (`StartMenu.shows_update`; Block, 2026-12-23: developer use only).
- **Signed updates (Block, 2026-12-26; pull request 894).**
  A launcher copy or a published build installs an update only when it is signed with the game's update key, the public half of which is `scripts/update/update_key.pem`; with no key in the file, such a copy says it can't tell a real update from a fake one and installs nothing.
  The update file is `{"manifest": "<base64 of the update's JSON>", "sig": "<base64 signature>"}`; the update's JSON holds `kind` (`source` or `windows`), `commit`, `save_version`, `zip`, `date`, `title` and `sha256`, and the signature is RSA with SHA-256 over exactly those bytes (`openssl dgst -sha256 -sign`).
  `.github/workflows/sign-update.yml` makes it: after "Playtest release" has published a `playtest-*` tag's prerelease, it checks that the tagged commit is on `main`, zips that commit's project files (`git archive`, so `build_commit.txt` names it), signs the update with `.github/scripts/sign_update.py`, checks the result against `main`'s `update_key.pem`, uploads the zip to the tag's prerelease and then `update.json` to the rolling release `game-update`.
  It runs as a `workflow_run` workflow, which always runs `main`'s copy of the file, and its job uses the GitHub environment `update-signing`, which holds the private key as the secret `UPDATE_SIGNING_KEY` and allows only `main`, so no branch, pull request or tag's own workflow can reach the key.
  If a signing run fails (no key yet, a key that doesn't match `update_key.pem`), re-run it from the Actions page once it is fixed; the prerelease itself is already published.
  The same workflow's `check-key` job is a dry run that publishes nothing: it signs a throwaway file with the secret and checks it against `main`'s `update_key.pem` whenever the workflow, the signing script or the key changes on `main`, and from "Run workflow" on the Actions page, so a missing or wrong key shows up before a playtest tag.
  **Making the key (Block, once).** The private key never goes into the repository, a chat or a note: only into the environment's secret, and a private backup.
  1. In Git Bash (it comes with Git for Windows), in a folder outside the repository: `openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:3072 -out update_signing.pem`.
  2. `openssl pkey -in update_signing.pem -pubout` prints the public key; it is safe to share and goes into `scripts/update/update_key.pem` and the PEM block near the end of `tools/playtest/play_game.bat` (the smoke test checks they match).
  3. On GitHub: Settings, Environments, New environment `update-signing`; under "Deployment branches and tags" choose "Selected branches and tags" and add the branch `main`; then "Add environment secret" named `UPDATE_SIGNING_KEY`, with the whole contents of `update_signing.pem` as its value.
  4. Keep `update_signing.pem` somewhere private and backed up (a password manager or a USB stick), and delete any other copy; a lost key means a new one, and copies made before it would need a new launcher or playtest build to trust the new key.
- Which commit this copy is (`GameUpdate.local_commit`): `scripts/update/build_commit.txt` holds `$Format:%H$` in the repository and is marked `export-subst` in `.gitattributes`, so `git archive` and GitHub's zip downloads write the commit into it; the Windows export writes it before exporting; a clone reads its own `.git` (`BuildInfo`).
- `UpdateCheck` is the node that does the requests (one at a time, an `HTTPRequest` on its own thread, 20 s timeout for checks and none for the download); the start screen checks once by itself when it opens for a copy that can install updates (question 2151), never in a headless run.
- **How to push an update (for Block; asked for by Kyle, 2026-12-23).**
  - Copies run through the playtest launcher: pushing a `playtest-YYYY-MM-DD` tag on `main` is the update (`docs/playtest/README.md`); "Playtest release" publishes the build and "Sign update" then signs the project files for launcher copies.
    The next time such a copy's start screen opens it sees the new build, and its Update button reads "Update: a new version is out".
    A merge to `main` on its own reaches only the developers' git clones (Block, 2026-12-26, changing his question 2153 answer).
  - When a merge bumps `SaveSystem.VERSION`, the Update page warns the player that worlds saved by their copy won't load after the update (they stay on disk); nothing extra is needed from the merge.
  - Co-op needs every player on the same version, and the page says so.
  - To give someone a copy: send them `tools/playtest/play_game.bat` and have them put it in an empty folder and double-click it.
    It downloads Godot 4.8 and the newest signed playtest build's project files (about 300 MB), checks both, imports and starts the game; afterwards they start the game with the same file.
    A launcher from before pull request 894 still updates: its copy installs the newest `main` once the old way, and from then on that copy takes only signed builds; send the new launcher to anyone setting up a new folder, since an old one takes its first copy from `main`.
    Windows only: the launcher is a `.bat`.
  - A git clone (Block's and Kyle's own copies): `git pull`; the page only says whether `main` has moved.
  - Exported builds (the CI's `StoneAndEmbers.exe`): not yet. They update only from an unlisted link that a published build carries, and nothing publishes one until the "Publish build" workflow Block chose in question 2150 is built (where builds are kept and who publishes them).
    Once that is chosen, publishing a build means: export it, write its commit into `scripts/update/build_commit.txt` and the link into `scripts/update/build_feed.txt` before exporting, upload the zip, then upload the link's signed file (`.github/scripts/sign_update.py sign --kind windows`, from a job in the `update-signing` environment) last, so no player sees the link before the zip is there.
    Never commit the link: the repository is public, and the CI artifacts of pull requests can be downloaded by anyone signed in to GitHub.
- A weekly playtest build published as a GitHub prerelease (`.github/workflows/playtest-release.yml`, `docs/playtest/README.md`; Block, 2026-12-24) is not an update feed: `build_feed.txt` stays empty in it, so it is "none" mode and has no Update button; players download the next prerelease by hand.
- Checks in `tests/smoke_updates.gd` (step `smoke_updates`): the kinds of copy, commits, save versions, the link's answer, the swap script and the Update page, with no network.
  `tests/smoke_update_signing.gd`: a signed update read, one changed after signing, signed with another key, of the other kind or with no checksum refused, a fixture signed by `sign_update.py` with openssl (its private key thrown away) passing the game's check, and the launcher holding the same key as the game and Godot's SHA-512.
