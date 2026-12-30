# Weekly playtest

Block asked for one playtest a week from one named build, with a short check sheet, so that what has been built gets played and the plan can say which priorities were actually played and when (2026-12-24, from the review of how the team works).
About 390 pull requests merged between 2026-12-21 and 2026-12-24, and every priority on [`STATUS.md`](../../STATUS.md) still ended with "check it in the playtest".
This page is the routine; the plan for the playtest's goals is [M6 playtest](../roadmap/m6-stone-age-playtest.md).

## Making the build (Block or Kyle, or an agent they ask)

1. Pick a commit on `main` whose checks are green.
   Don't merge anything that bumps the save version in the hour before, so the number is the same for everyone.
2. Tag it and push the tag: `git tag playtest-YYYY-MM-DD <commit>` then `git push origin playtest-YYYY-MM-DD`.
   The tag name must start with `playtest-`.
3. The `Playtest release` workflow (`.github/workflows/playtest-release.yml`) exports the Windows build with the same checks as the normal export, refuses a tag that isn't on `main`, and publishes a GitHub prerelease named for the tag.
   Its text gives the commit, the save version and the changes since the previous playtest tag (the first playtest tag has no list of changes, since that would be the whole history and GitHub refuses a release text that long).
   It takes about as long as the normal export (10 to 20 minutes).
4. Everyone downloads that one zip from the Releases page, unzips it and runs `StoneAndEmbers.exe`.
   Co-op needs everyone on the same build.
   Nobody plays the weekly playtest from a clone or a test copy with other branches merged in (the "Test what will merge" rule in `CLAUDE.md`).

The prerelease is public, as the repository is.
The exported build in it has no Update button link, so it doesn't update itself.
Once it is published, the "Sign update" workflow signs the tagged commit's project files and makes them the update for copies run by the playtest launcher (Block, 2026-12-26; `docs/design/updates.md`, "Signed updates"); if that run waits for or fails on the signing key, the prerelease is still there.
To remove one, delete the release and the tag on GitHub.

## The shared test branch (between weekly playtests)

Block asked for a shared test branch so that Kyle's and Block's finished work can be played together at once, without waiting for each pull request to reach `main` (2026-12-30).
It is the branch `playtest`, and it is separate from the weekly `playtest-YYYY-MM-DD` tags above: nothing on it is published as a release or offered as an update to players.

- When a piece is finished, merge its branch into `playtest` and push; no pull request is needed for that.
- Every push runs the smoke test and the Windows export on the newest commit, as on `main`.
  The export runs on Block's PC while the repository variable `PC_RUNNER` is `on`, so it waits while that PC is off.
- Both people play the same tested build, from the Test builds page of BlockDevStudio or the run's `StoneAndEmbers-windows` artifact.
- When a build works, it goes to `main` as one reviewed pull request.
  The checks that run only on pull requests (the lint, the visual sheet, the save version, and items that nothing gives or uses) run there, not on `playtest`.
- A bug found in a test build is fixed on the branch that caused it, then merged into `playtest` again.
- Never force-push `playtest`, and never start a new branch from it: new work starts from `origin/main`.

## Playing it

Play two people in co-op if you can, starting a new world and not coaching each other: the goal is whether a new player can act on what the game tells them.
Take 60 to 90 minutes, or until night 3 (the M6 goal: a hafted tool, a fire that keeps going and an enclosed shelter by night 3, with night 1 dangerous but fair).
Note anything you had to ask the other person about.

## Check sheet

Each playtest's own sheet, with what is new for a player that week, is in `docs/playtest/sheets/` (first one: [2026-12-26](sheets/2026-12-26.md)); the standing block below is the base it builds on.
What merged since the build before, sorted by system with each save version change, comes from `python3 tools/playtest/change_notes.py` (chosen by Block on a card, 2026-12-26); the person or agent writing a sheet picks from it what a player will meet.
Mark each line yes, no or "didn't reach it", with a few words on a no.
Copy this block into the playtest's report (below) and fill it in.

Survival clarity (priority 1)
- [ ] When something hurt or went wrong (cold, hunger, thirst, no healing), the game said why without anyone explaining.
- [ ] You always knew the next thing to do from the hints, the journal or the field guide.
- [ ] No hint was wrong, out of date or asked for something you couldn't make yet.

Camp storage (priority 2)
- [ ] Gathered stock could be put away and found again without losing items.
- [ ] Storage hints (Q, right click, E) matched what the click did.
- [ ] Nothing vanished from racks, pits, vessels or haulers.

Fire (priority 3)
- [ ] A fire lasted long enough to be worth lighting, and said when it needed fuel.
- [ ] Banking embers and refuelling in bulk worked without much clicking.

Building (priority 4)
- [ ] The placement preview told you why a piece couldn't go somewhere.
- [ ] Walls, roofs, beams and the whole-block walls went up without fighting the game.
- [ ] Taking a piece down gave back sensible materials.

Field guide and inspect (priority 5)
- [ ] The guide search found what you typed, and G opened the page for what you looked at.
- [ ] The next step for what you were making was on its page.

Whole run
- [ ] By night 3: a hafted tool, a fire that keeps going, an enclosed shelter.
- [ ] Night 1 felt dangerous but fair.
- [ ] No freeze over about a second, no crash, no co-op desync.
- [ ] F10 report saved and added if the run felt slow (machine and preset in its first lines).

Bugs: use F8 (Esc, Report a bug) and send the report; that is how they reach the people fixing them.

## After the playtest

1. File the results in `docs/playtest/results/YYYY-MM-DD.md`: the tag, who played on what machine, the check sheet filled in, and what to fix first.
   Never put IP addresses, email addresses, user names or folder paths in it; the repository is public.
2. Update each priority's "Played" line in [`STATUS.md`](../../STATUS.md): the tag and date for the ones that were played, and a short result ("yes", "partly", "no, see the report").
   A priority with no new "Played" date wasn't played this week, and the page says so.
3. Anything a no turns up that needs a decision becomes an open question as usual (`docs/questions/`); a bug becomes a pull request or a line in the roadmap file for that part.
   Only Block or Kyle reorder the priorities.
