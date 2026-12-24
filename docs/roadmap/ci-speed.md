# CI speed

The repository is on GitHub's free plan, which runs at most 20 jobs at once, and a pull request that changes code uses 9 (the `changes` job, 4 smoke shards, 2 walk runs, the `smoke` summary and the Windows export) plus lint.
By 2026-12-24 more than 140 runs were waiting in the queue.
Block asked for the fixes below on 2026-12-24 and ruled out a paid plan for now.

## Done (pull request for branch `claude/ci-speedup`)

- **A newer push cancels the older run of the same pull request.** All three workflows (`smoke-test.yml`, `export-windows.yml`, `lint.yml`) have a `concurrency` group per pull request with `cancel-in-progress`, so merging main into a pull request, or pushing a fix, stops the run it replaces instead of queuing beside it.
  Runs on `main` are never cancelled: each push to `main` is its own group.
  The `smoke` summary job runs when a shard failed but not when the run was cancelled, so a cancelled run frees its runners at once.
- **Draft pull requests skip the walk and the Windows export.** The two `walk frame times` jobs still start and report their checks, as the docs-only skip does, but skip their Godot steps; the smoke shards and lint still run.
  The Windows export job is skipped whole on a draft (it is not a required check).
  Marking a pull request ready for review starts a full run, walk and export included, so the required checks a merge needs come from that run.
- **Threads stop merging main into a pull request that is only waiting.** The "Protect main" ruleset does not require a branch to be up to date before merging, so a waiting pull request merges main only when it conflicts with main, when main changed something it depends on, or just before it is merged (rule in `CLAUDE.md`, "Workflow").

## Partly built: a self-hosted runner on Block's PC

A GitHub Actions runner on Block's PC (Henrys_Rig) would run jobs beside GitHub's 20.
The repository is public, so a runner there could run code from a stranger's fork pull request on Block's PC; it is set up only with these safeguards, and only after Block says yes to the exact plan:

- The repository's Actions setting requires approval before workflows run for every outside contributor.
- The runner lives in its own folder under `B:\gmae dev engine\tools`, runs as a Windows service under a non-administrator account, and is given labels so only the jobs chosen for it use it.

Status: plan written, waiting for Block's yes before anything is installed or any repository setting changes.
Next step: once he agrees, install the runner, then point one job at it on a test pull request (its Windows job steps differ from the Linux ones, so the jobs that move need their steps checked on Windows).
