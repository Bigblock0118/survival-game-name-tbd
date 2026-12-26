# Questions 2150 to 2153: the Update button

Raised by the start screen's Update button (asked for by Kyle, 2026-12-22; `docs/design/updates.md`, `docs/roadmap/hardware-targets.md`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

2150. **Where are the builds for friends kept, and who publishes them?**
      Kyle chose (2026-12-22) that friends' exported builds update from an unlisted link that only the game knows, and that a build goes out only when Block chooses, not on every merge, so untested builds don't reach players.
      The repository is public, so the link must never be committed: only the run that publishes a build writes it into that build (`scripts/update/build_feed.txt`), and the CI artifacts of pull requests never get it.
      The game side is built: it reads a small JSON file at the link (`GameUpdate.read_feed`) naming the build's commit, save version and zip.
      Options: (a) **a "Publish build" workflow that only Block starts by hand (workflow_dispatch), which exports the build and uploads the zip and the link's file to a storage bucket (Cloudflare R2 or similar, free at this size) under a long random path, with the bucket's keys and the link in repository secrets** (recommended: one press for Block, nothing public to browse, and nobody else can publish); (b) Block uploads each zip by hand to a cloud drive and edits the link's file there (no keys in GitHub, but more steps each time and drives rarely give stable direct links); (c) releases on a second, private GitHub repository (properly private, but every copy of the game would carry a sign-in key to it).
      Needs Block's yes, since it is his game; until then no build is published and exported builds say they can't update themselves.
      **Answered by Block (2026-12-23, on a card): (a), a "Publish build" workflow that only Block starts by hand, uploading to a storage bucket under a long random path, with its keys and the link in repository secrets.** Not built yet: the bucket and its secrets need setting up first, so until then no build is published.
2151. **Should the start screen look for an update by itself when it opens?**
      Built as yes for a copy that can install updates (one request to GitHub, or to the link, when the start screen opens; a clone or a copy that can't update only checks when Update is pressed).
      Options: (a) **yes, as built** (recommended: the button then says "a new version is out" without a press); (b) only when Update is pressed; (c) a setting in Options.
      **Answered by Block (2026-12-23, on a card): (a), yes, as built.**
2152. **Should the playtest launcher in the repository (`tools/playtest/play_game.bat`) be how source copies are shared?**
      It downloads Godot 4.8 and the newest main the first time, and installs what the Update button downloads; Kyle's PC copy moves to it.
      Options: (a) **yes, keep it in the repository and point testers who run from source at it** (recommended: one file to give someone, and it stays in step with the button); (b) keep it only on Kyle's PC.
      **Answered by Block (2026-12-23, on a card): (a), keep it in the repository for testers who run from source.**
2153. **Should copies run from the launcher follow `main`, or a branch Block moves by hand?**
      Today the Update button offers every new commit on `main`, so each merge reaches these players at once (`docs/design/updates.md`, "How to push an update").
      Kyle chose that exported builds for friends go out only when Block chooses (question 2150), so untested builds don't reach them; this asks the same for launcher copies.
      Options: (a) **follow `main`, as built** (recommended while only Block, Kyle and a few testers play: no extra step for Block, and testers see fixes at once); (b) follow a `playtest` branch that Block moves to a commit he has played (one line to change, `GameUpdate.BRANCH`; testers update less often); (c) follow the newest published build once question 2150 is answered.
      **Answered by Block (2026-12-23, on a card): (a), follow `main`, as built.**
      **Changed by Block (2026-12-26, on a card, "Only builds you publish"): launcher copies install only the signed project files of a playtest build he publishes by pushing a `playtest-*` tag, so single merges no longer reach them (pull request 894, `docs/design/updates.md`, "Signed updates").**
