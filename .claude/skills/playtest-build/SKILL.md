---
name: playtest-build
description: Make the weekly playtest's tagged Windows build and file its results afterwards. Use when Block or Kyle ask for a playtest build, a playtest tag or a release to play from, or hand over a played check sheet to file.
---

# The weekly playtest build

The routine and the check sheet are in `docs/playtest/README.md`; the rule is "The weekly playtest is played from a tagged build" in `.claude/rules/ci.md`.
A tag publishes a public prerelease, so push one only when Block or Kyle ask for the build.

## Making the build

1. Pick the commit: the newest one on `main` whose checks are all green.
   ```
   git fetch origin main
   git log --oneline -5 origin/main
   gh api repos/Bigblock0118/survival-game-name-tbd/commits/<sha>/check-runs --jq '.check_runs[] | "\(.conclusion) \(.name)"' | sort | uniq -c
   ```
   Every line should read `success`.
2. See that nothing that bumps the save version merged in the hour before, and note the number for the people playing.
   ```
   git show <sha>:scripts/save/save_system.gd | grep "const VERSION"
   ```
3. Tag that commit and push the tag. The name must start with `playtest-`, with the day of the playtest.
   ```
   git tag playtest-YYYY-MM-DD <sha>
   git push origin playtest-YYYY-MM-DD
   ```
4. The `Playtest release` workflow exports the build, refuses a tag that isn't on `main`, and publishes a prerelease named for the tag (10 to 20 minutes).
   ```
   gh api repos/Bigblock0118/survival-game-name-tbd/releases/tags/playtest-YYYY-MM-DD --jq '.html_url, .assets[].name'
   ```
5. Give the person the release's link, the commit and the save version, and tell each tester pair to use the same zip and follow the included `Joining.md`.
6. For the playtest's own check sheet (`docs/playtest/sheets/`), list what merged since the last playtest build, sorted by system.
   ```
   git fetch origin main --tags
   python3 tools/playtest/change_notes.py --until playtest-YYYY-MM-DD
   ```
   With no earlier playtest tag, name the start: `--since YYYY-MM-DD`, a tag or a commit.
   It lists every pull request; pick what a player will meet for the sheet, since tools and tests are in its last section.

If the workflow fails, read its log (skill `failing-check`) and fix the cause on `main` through a pull request.
The fixed commit needs a tag of its own: the person deletes the failed release and tag on GitHub first (`docs/playtest/README.md`), or says which other name starting with `playtest-` to use.

## After the playtest

1. File the results as `docs/playtest/results/YYYY-MM-DD.md` on a branch: the tag, who played on what machine (plain labels such as block and kyle), the check sheet from `docs/playtest/README.md` filled in, and what to fix first.
   No IP addresses, email addresses, user names or folder paths: the repository is public.
2. In `STATUS.md`, change each priority's `Played:` line to the tag, the date and a short result ("yes", "partly", "no, see the report") for the ones that were played, and leave the others as they are.
3. List the tuning numbers recorded "as built until a playtest", for Block or Kyle to keep or change:
   ```
   python3 .github/scripts/tuning_questions.py
   ```
   Each one they answer becomes `**Answered by ...**` in its question file (skill `open-question`).
4. A "no" that needs a decision becomes an open question; a bug becomes a pull request or a line in that part's roadmap file.
   Only Block or Kyle reorder the priorities.
5. It is a docs-only pull request, so its checks pass in seconds.
