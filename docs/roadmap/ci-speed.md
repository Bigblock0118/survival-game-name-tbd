# CI speed

The repository is on GitHub's free plan, which runs at most 20 jobs at once, and a pull request that changes code uses 9 (the `changes` job, 4 smoke shards, 2 walk runs, the `smoke` summary and the Windows export) plus lint.
By 2026-12-24 more than 140 runs were waiting in the queue.
Block asked for the fixes below on 2026-12-24 and ruled out a paid plan for now.

## Done (pull request 734)

- **A newer push cancels the older run of the same pull request.** All three workflows (`smoke-test.yml`, `export-windows.yml`, `lint.yml`) have a `concurrency` group per pull request with `cancel-in-progress`, so merging main into a pull request, or pushing a fix, stops the run it replaces instead of queuing beside it.
  Runs on `main` were never cancelled then; since pull request 792 only the newest push to `main` is tested (below).
  The `smoke` summary job runs when a shard failed but not when the run was cancelled, so a cancelled run frees its runners at once.
- **Draft pull requests skip the walk and the Windows export.** Since pull request 792 a draft skips the smoke shards too and runs only the quick checks (below).
  The Windows export job is skipped whole on a draft (it is not a required check).
  Marking a pull request ready for review starts a full run, walk and export included, so the required checks a merge needs come from that run.
- **Threads stop merging main into a pull request that is only waiting.** The "Protect main" ruleset does not require a branch to be up to date before merging, so a waiting pull request merges main only when it conflicts with main, when main changed something it depends on, or just before it is merged (rule in `CLAUDE.md`, "Workflow").

## Done: both sets of runners at once, quick checks on drafts, only the newest main (pull request 792)

Measured on 2026-12-24 at 10:30 UTC, a few hours after pull request 734: 441 smoke test runs had started since midnight UTC (about 42 an hour), and the PC's six runners could finish about 11 an hour.
200 jobs were waiting, every one of them for the PC, while none waited for GitHub's 20 runners.
A shard did 4 to 13 minutes of work after waiting 20 to 35, and seven runs that had passed every test were waiting for the 6 second `smoke` summary job, one of them for an hour and a half.
Block asked for these fixes the same day ("anything we can do to prioritize usage and clear bottlenecks"):

- **GitHub's runners carry the required checks, and the PC can share them.** The four smoke shards and the two walk jobs run on GitHub's runners; the Windows export, which is not a required check, runs on Block's PC while `PC_RUNNER` is `on`.
  Smoke shards 1 and 3 (the shorter ones, about 4 and 6 minutes on the PC) move to the PC as well while a second repository variable, `PC_SHARDS`, is `on`, so both sets of runners work at once.
  `PC_SHARDS` starts unset, for two reasons measured the same morning: the PC still had about 200 jobs of older runs waiting, so anything sent there waited hours, and with six runners working at once on the one PC, shard 4's microsecond timing checks failed there on two pull requests (766 and 672) while passing on GitHub's runners.
  Block sets it to `on` (repository Settings, Secrets and variables, Actions, Variables) once the old queue is gone, if the PC should share the load, and back to anything else if a shard starts failing only there.
  Block had it turned `on` on 2026-12-24 at 15:24 UTC, once the queue was down to about a dozen runs.
  A workflow can't say "whichever runner is free", so which shards can go to the PC is fixed in the shard matrix (`pc: true` or `false` in `smoke-test.yml`); move a shard across by changing its line there.
  The `changes` job and the `smoke` summary take seconds and always run on GitHub's runners, so they never wait behind a ten-minute shard; so does every job of a docs-only pull request.
  GitHub's 20 runners alone have room for about 25 runs an hour instead of the PC's 11, and more with shards 1 and 3 on the PC (estimates from the job times above).
- **A draft pull request runs only the quick checks.** The `changes` job (a JSON key used twice, question numbers) and the lint run on every push; the smoke shards and the walk are skipped whole until the pull request is marked ready for review, which starts the full run.
  60 of the 89 open pull requests were drafts, each running all four shards on every push.
  The skip is at job level on purpose: a matrix job skipped whole reports under its unexpanded name, so a draft's required `smoke shard 1` to `4` and `walk frame times (...)` checks stay "expected" instead of green, and a pull request can't be merged on a draft's run in the minute after it is marked ready.
  The `smoke` summary still reports on a draft (it says only the quick checks ran), so the shard and walk checks must stay required in the "Protect main" ruleset.
  Run the smoke test locally before marking a pull request ready, as the rules already asked; CI no longer does it for a draft.
- **Only the newest push to `main` is tested.** Runs on `main` share one concurrency group: a run that has started finishes, and a newer push replaces the one still waiting behind it (the same for the Windows export).
  54 runs that day re-tested `main` after merges that had each passed as a pull request, and 12 were still waiting when `main` had long moved on.
  If `main` breaks, the cause is one of the merges since the last green run, not one exact merge.
- **A docs-only push to `main` still runs every Godot job, on purpose (checked 2026-12-27).**
  The docs-only skip reads the pull request's file list, so only pull requests have it; a push to `main` always runs the shards and the walk.
  Skipping it for a docs-only push would be unsafe with the newest-push-only rule above: the docs run would replace a code push still waiting in the same group, and that code would never be tested on `main`.
  A docs merge that lands right after a code merge instead tests both together, which is the point of the rule.
  The cost is one set of shard runs per docs merge; the shards cut on 2026-12-27 (9 to 17 minutes each in the first run) keep it small.

Not done: a merge queue, which GitHub offers only to repositories owned by an organization, not to a personal account's.

## First draft on main: shards rebalanced, the import kept between runs (pull request 864)

Asked for by Block on 2026-12-25, from the tools review (`docs/roadmap/agent-tools.md`).

- **The smoke shards are cut in new places.** In the last green run on main before this (2026-12-24, commit 3f0e0f30), shard 2 took 946 s on a GitHub runner, shard 4 took 447 s, and shards 1 and 3 took 167 and 221 s on Block's PC, so a ready pull request waited about 16 minutes, nearly all of it for shard 2.
  Six steps made up most of it: `smoke_sea` (233 s), `smoke_region_jobs` (197 s), `smoke_basins` (116 s), `smoke_sea_waves`, `smoke_tidal_weir` and `smoke_sea_life` (about 50 s each).
  `SHARD_STARTS` was `smoke_regions`, `test_save_load`, `smoke_crucible`; it is now `smoke_sea`, `smoke_region_jobs`, `smoke_crucible`.
  No step, check or order changed, only where the list is cut, and the workflow's shard matrix is the same.
  Timed on one machine (a 4-core cloud container, shards one after another, each with about 120 s of setup): whole shards took 246, 907, 344 and 608 s before and 437, 511, 535 and 608 s after.
  The first two runs with all four shards on GitHub's runners (2026-12-25: pull request 864's own, commit bd5fa59f, then main's, commit 8dd614ed) took 7 min 13 s, 9 min 49 s, 7 min 11 s and 12 min 41 s a shard, then 6 min 49 s, 11 min 49 s, 12 min 23 s and 8 min 16 s.
  So the wait fell from about 16 minutes to 12 or 13, not to the 8 forecast here before.
  The same step ran nearly twice as slow on one runner as on another (`smoke_region_jobs` 134 s and 238 s, `smoke_coop_land` 97 s and 61 s), and which shard was longest changed between the two runs.
  Their steps printed 257, 375, 284 and 509 s, then 243, 466, 495 and 329 s (the rest of each job is setup and the import): by the mean of the two, 250, 420, 390 and 419 s, the three long shards are level.
  A third cut at `remesh_typical_chunk_ms` was tried after the first run and dropped when the second showed shard 3 as the longest (pull request 866); moving the cuts again would gain under a minute.
  What is left to gain is in the long steps themselves (`smoke_sea` took 229 and 281 s, `smoke_region_jobs` 134 and 238 s) or in a fifth shard; these are suggestions, and nobody has asked for either.
  If one shard grows again, move the names by the step times a run prints, as `CLAUDE.md` says.
- **The import is kept between runs on GitHub's runners.** The import step took 62 to 79 s in each job there, and CI kept only the Godot download.
  The smoke shards and the two walk jobs now restore the `.godot` folder that main last saved, then run the import as before, which only does what changed.
  Timed in a cloud container on a fresh checkout: 89 s with no `.godot`, 15 s with a restored one, and a picture changed afterwards was imported again.
  Only a run on `main` saves one, from shard 4 and only when a `.import` file was added, changed or removed, so pull requests cannot fill the repository's cache; Block's PC imports in about 26 s and skips the cache.
  Main's first run after the merge (commit 8dd614ed) found none, imported from nothing in 61 to 76 s a job and saved one from shard 4; what a restored one saves on GitHub's runners has not been measured yet.
  The Windows export and the playtest release are left alone: they run on the PC or rarely.

## First draft on main: gates the repository had but didn't run (asked for by Block, 2026-12-28; pull request 1168)

- `tools/lint/known_traps.py --strict` fails on the known GDScript traps, in the `changes` job and in the `check_gd.sh` edit hook.
- `tools/progression/progression_check.py --against` fails a change that leaves an item with no giver or no use.
- A `boot test` job runs `tests/boot_test.gd` on ready pull requests, about 5 minutes; the required `smoke` check covers it, so the "Protect main" ruleset needs no change.
  It takes one more of GitHub's job slots for each code pull request.

## Done: CI survives GitHub's API limit (decided by Block, 2026-12-24)

On 2026-12-24 from about 16:59 UTC the repository's Actions token ran out of its hourly GitHub API allowance, and every pull request's Smoke test failed at the `changes` job's draft check (`API rate limit exceeded for installation`), so the shards and the walk were skipped and `smoke` went red with nothing wrong in the code.
Block chose to fix it in CI ("Yes, fix it" on a card).

- **The `changes` job keeps going when the API refuses.** The draft state falls back to the one the run started with (`github.event.pull_request.draft`), and the list of changed files, the added files and the save version's diff come from git (the merge commit against its first parent, which the job now checks out two commits deep).
- **The overlap report reads pull requests from git.** `pr-overlap.yml` runs `pr_overlap.py --git`: one trees-only fetch of every open pull request's head and the branches they merge into, then git for each one's files, commits and how far it is behind, so a run makes about four API calls instead of one or more per open pull request (about 85 a push with 80 open).
  Its report is the same as before, except that "merged since the branch last took main in" now counts every merge, not only those in the first 250 commits the compare API lists.
  Anything git can't answer falls back to the API, and the script still never fails a run.

## Done: a self-hosted runner on Block's PC (pull request 734)

A GitHub Actions runner on Block's PC (Henrys_Rig: 20 threads, 32 GB) runs jobs beside GitHub's 20.
The repository is public, so a runner there could run code from a stranger's fork pull request on Block's PC; Block approved this setup on 2026-12-24 and it was installed the same day:

- **Outside pull requests wait for approval.** The repository's Actions setting "Approval for running fork pull request workflows" is "all external contributors" (it was "first-time contributors"), so no outside pull request runs anything until Block or Kyle approves it. Kyle and branches pushed to this repository are not outside contributors and run as before.
  On top of that, a fork's pull request never goes to the PC: the `runs-on` expression sends it to GitHub's runners.
- **Linux, inside WSL 2, not Windows itself.** The CI steps are Linux shell steps, and the generation fingerprint is only checked on Linux, so a Windows runner would weaken the smoke gate.
- **Kept apart from Block's files.** Its own Ubuntu 24.04 WSL install, named `ci-runner`, stored in `<engine folder>\tools\ci-runner\distro`. Its `/etc/wsl.conf` turns off mounting the Windows drives and calling Windows programs. Six runner copies (`henrys-rig-1` to `-6`, in `/home/runner/runner1` to `6`) run as systemd services under the ordinary user `runner`; there were three until Block asked for three more on 2026-12-24, when every pull request started using them and they became the queue. WSL holds at most half the PC's memory (its default, about 15 GB).
  Each copy has its own home folder (`/home/runner/home1` to `6`, set by a systemd drop-in `home.conf`) and its own `/tmp` (`PrivateTmp=yes` in a drop-in `tmp.conf`, added 2026-12-24 after Windows exports failed without a message: copies sharing `/tmp` wrote the same `/tmp/pack.zip` and `/tmp/godot.zip`) with its work folder inside it (`homeN/work`, `workFolder` in each runner's `.runner` file): jobs keep Godot in `~/godot`, and `actions/cache` restores `~` paths relative to the work folder, so the two must sit the way they do on GitHub's runners, and copies sharing one `~` would unpack Godot over each other.
  Installed in it beyond Ubuntu's own: `curl unzip zip git jq gh python3`, and the libraries Godot loads (`libfontconfig1 libgl1 libxcursor1 libxinerama1 libxrandr2 libxi6 libasound2t64 libpulse0`). A job step that needs another tool installs it or stays on GitHub's runners.
  A Windows scheduled task, "Stone and Embers CI runner (WSL)", starts at Block's logon and keeps the WSL install running so the runners stay online; disabling it stops them.
  Since 2026-12-24 it also starts every 5 minutes (it does nothing while already running): that day Windows Update installed a new WSL (3.0.5) at 15:21 UTC, which shut WSL down, cut off the job running then and ended the task, so the runners would have gone offline until the next logon. Such an update can cut off a job again; re-run it.
- **Only chosen jobs, behind two switches.** While the repository variable `PC_RUNNER` is `on`, the Windows export runs on the runners labelled `henrys-rig`, and smoke shards 1 and 3 do too while `PC_SHARDS` is also `on`; any other value sends them back to GitHub's runners.
  Shards 2 and 4, the `changes` job, the `smoke` summary, the two walk jobs and lint always stay on GitHub: the walk's frame limits were set on GitHub's runners and a much faster PC would loosen them, and the rest is there so both sets of runners work at once (pull request 792, below; pull request 734 first sent all four shards, `changes` and `smoke` to the PC).
  First test, 2026-12-24 on pull request 734: all 4 smoke shards passed on the PC in 4 to 9 minutes each.
  A code pull request then took 3 of GitHub's 20 slots instead of 10; since pull request 792 it takes 8 (6 with `PC_SHARDS` on, and then 2 of the PC's 6).

**When the PC will be off for a while, set `PC_RUNNER` to `off`** (repository Settings, Secrets and variables, Actions, Variables; or `gh variable set PC_RUNNER --body off`), or jobs routed to it wait until it is back.
Jobs already queued for the PC keep waiting for it after the switch, and on `main` they hold every later push behind them: cancel those runs too (on 2026-12-24 one such run left `main` untested from 22:13 UTC until it was cancelled at 02:05 UTC the next day).
If the PC gets slow while working or playing, turn the extra three off from PowerShell (and back on with `enable --now` in place of `disable --now`); jobs then wait for the first three:

```
wsl -d ci-runner -u root -- systemctl disable --now actions.runner.Bigblock0118-survival-game-name-tbd.henrys-rig-4 actions.runner.Bigblock0118-survival-game-name-tbd.henrys-rig-5 actions.runner.Bigblock0118-survival-game-name-tbd.henrys-rig-6
```

To stop all of them for a while, set `PC_RUNNER` to `off` (above), or end the scheduled task and run `wsl --terminate ci-runner`.

To remove the runner: set `PC_RUNNER` to `off`, delete the runners in the repository's Actions runner settings, unregister the scheduled task, and run `wsl --unregister ci-runner`.

## First draft on main: a fast tier and a quicker world setup (asked for by Block, 2026-12-28; pull request 1185)

Block asked for a test tier that runs in under a minute before a push and on drafts, and approved the short spec on a card ("Build it all").

- **Fast tier.** `-- --fast` on the smoke test makes no world and runs the steps listed in `tests/fast_steps.txt`: 132 steps and 2,884 checks of about 15,900, in about 40 s in a 4-thread cloud container.
  A new step counts as slow unless someone adds it to the list, and `tests/smoke_step_list.gd` fails on a name there that is no step.
- **Where it runs.** The push hook (`.githooks/pre-push`) runs it instead of the whole suite, and the `fast tier` job runs it on draft pull requests.
  The required `smoke` check fails when that job does, so the ruleset is unchanged.
- **Quicker setup.** Only shard 1 and a whole run make the test world a second time on one thread, to show the generator is deterministic, and shard 1 reuses it as its first fixture world.
  Setup in the same container takes about 40 s without it and 100 s with it.
- **Left out.** Saving the world to disk between runs (at most about 35 s more, and tests would check a loaded copy) and the boot test in the fast tier (about 5 minutes).

## First draft on main: fewer merges of main into branches (asked for by Block, 2026-12-29)

Block: "Merge `main` in only when there's a conflict or just before merging. The rule already exists, but the history shows it isn't being followed."
Counted on 2026-12-29 over pull requests merged since 12-27 or still open: 444 merges of `main` into branches, 160 of them for a conflict.
Of the 284 that merged cleanly, 167 were followed by another one on the same branch.
Three texts asked for more merges than that rule: "Test what will merge" (before every look), `AGENTS.md` (at the start of every session) and the overlap report (whenever a branch was 15 pull requests behind).
All three now say the same as the rule, and the older step of merging `main` in before a look (Block, 2026-12-24) is dropped.
No check fails a branch for it: from the history alone a needless merge looks the same as the last one before merging.

## First draft on main: a fifth smoke shard (decided by Block, 2026-12-29)

Block picked "Add a fifth shard" on a card, over a fifth and a sixth or only rebalancing the four.
Measured over 8 full runs, scaled for runner speed: the slowest of the four shards had about 16 minutes of steps, four rebalanced would have about 14, five about 12 and six about 10.
The sea places pack merged the same night: over 4 `main` runs with it, the slowest of four had about 19 minutes of steps, and of these five about 15.
The walk takes about 2 minutes, so the shards set how long a full check runs, and each extra shard adds about 1 to 2 minutes of runner time for its own setup.
The ruleset is unchanged: the required `smoke` check fails when any shard does.
