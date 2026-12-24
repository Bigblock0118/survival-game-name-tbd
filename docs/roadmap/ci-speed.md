# CI speed

The repository is on GitHub's free plan, which runs at most 20 jobs at once, and a pull request that changes code uses 9 (the `changes` job, 4 smoke shards, 2 walk runs, the `smoke` summary and the Windows export) plus lint.
By 2026-12-24 more than 140 runs were waiting in the queue.
Block asked for the fixes below on 2026-12-24 and ruled out a paid plan for now.

## Done (pull request 734)

- **A newer push cancels the older run of the same pull request.** All three workflows (`smoke-test.yml`, `export-windows.yml`, `lint.yml`) have a `concurrency` group per pull request with `cancel-in-progress`, so merging main into a pull request, or pushing a fix, stops the run it replaces instead of queuing beside it.
  Runs on `main` are never cancelled: each push to `main` is its own group.
  The `smoke` summary job runs when a shard failed but not when the run was cancelled, so a cancelled run frees its runners at once.
- **Draft pull requests skip the walk and the Windows export.** The two `walk frame times` jobs still start and report their checks, as the docs-only skip does, but skip their Godot steps; the smoke shards and lint still run.
  The Windows export job is skipped whole on a draft (it is not a required check).
  Marking a pull request ready for review starts a full run, walk and export included, so the required checks a merge needs come from that run.
- **Threads stop merging main into a pull request that is only waiting.** The "Protect main" ruleset does not require a branch to be up to date before merging, so a waiting pull request merges main only when it conflicts with main, when main changed something it depends on, or just before it is merged (rule in `CLAUDE.md`, "Workflow").

## Done: a self-hosted runner on Block's PC (pull request 734)

A GitHub Actions runner on Block's PC (Henrys_Rig: 20 threads, 32 GB) runs jobs beside GitHub's 20.
The repository is public, so a runner there could run code from a stranger's fork pull request on Block's PC; Block approved this setup on 2026-12-24 and it was installed the same day:

- **Outside pull requests wait for approval.** The repository's Actions setting "Approval for running fork pull request workflows" is "all external contributors" (it was "first-time contributors"), so no outside pull request runs anything until Block or Kyle approves it. Kyle and branches pushed to this repository are not outside contributors and run as before.
  On top of that, a fork's pull request never goes to the PC: the `runs-on` expression sends it to GitHub's runners.
- **Linux, inside WSL 2, not Windows itself.** The CI steps are Linux shell steps, and the generation fingerprint is only checked on Linux, so a Windows runner would weaken the smoke gate.
- **Kept apart from Block's files.** Its own Ubuntu 24.04 WSL install, named `ci-runner`, stored in `B:\gmae dev engine\tools\ci-runner\distro`. Its `/etc/wsl.conf` turns off mounting the Windows drives and calling Windows programs. Six runner copies (`henrys-rig-1` to `-6`, in `/home/runner/runner1` to `6`) run as systemd services under the ordinary user `runner`; there were three until Block asked for three more on 2026-12-24, when every pull request started using them and they became the queue. WSL holds at most half the PC's memory (its default, about 15 GB).
  Each copy has its own home folder (`/home/runner/home1` to `3`, set by a systemd drop-in `home.conf`) with its work folder inside it (`homeN/work`, `workFolder` in each runner's `.runner` file): jobs keep Godot in `~/godot`, and `actions/cache` restores `~` paths relative to the work folder, so the two must sit the way they do on GitHub's runners, and copies sharing one `~` would unpack Godot over each other.
  Installed in it beyond Ubuntu's own: `curl unzip zip git jq gh python3`, and the libraries Godot loads (`libfontconfig1 libgl1 libxcursor1 libxinerama1 libxrandr2 libxi6 libasound2t64 libpulse0`). A job step that needs another tool installs it or stays on GitHub's runners.
  A Windows scheduled task, "Stone and Embers CI runner (WSL)", starts at Block's logon and keeps the WSL install running so the runners stay online; disabling it stops them.
- **Only chosen jobs, behind a switch.** While the repository variable `PC_RUNNER` is `on`, the `changes` job, the 4 smoke shards, the `smoke` summary and the Windows export run on the runners labelled `henrys-rig`; any other value sends them back to GitHub's runners.
  The two walk jobs and lint stay on GitHub: the walk's frame limits were set on GitHub's runners and a much faster PC would loosen them. When the walk has nothing to run (a draft or a docs-only change), its two jobs report from the PC too.
  First test, 2026-12-24 on pull request 734: all 4 smoke shards passed on the PC in 4 to 9 minutes each.
  A code pull request then takes 3 of GitHub's 20 slots instead of 10.

**When the PC will be off for a while, set `PC_RUNNER` to `off`** (repository Settings, Secrets and variables, Actions, Variables; or `gh variable set PC_RUNNER --body off`), or jobs routed to it wait until it is back.
If the PC gets slow while working or playing, turn the extra three off from PowerShell (and back on with `enable --now` in place of `disable --now`); jobs then wait for the first three:

```
wsl -d ci-runner -u root -- systemctl disable --now actions.runner.Bigblock0118-survival-game-name-tbd.henrys-rig-4 actions.runner.Bigblock0118-survival-game-name-tbd.henrys-rig-5 actions.runner.Bigblock0118-survival-game-name-tbd.henrys-rig-6
```

To stop all of them for a while, set `PC_RUNNER` to `off` (above), or end the scheduled task and run `wsl --terminate ci-runner`.

To remove the runner: set `PC_RUNNER` to `off`, delete the runners in the repository's Actions runner settings, unregister the scheduled task, and run `wsl --unregister ci-runner`.
