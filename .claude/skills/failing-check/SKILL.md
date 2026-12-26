---
name: failing-check
description: Track down why a CI check on a pull request or on main is red, cancelled or stuck, and what to do about it. Use when a check fails, a required check stays "expected" or "cancelled", or a run waits without starting.
---

# Track down a failing check

The gate's rules are "The smoke test is the gate" in `CLAUDE.md` and `.claude/rules/ci.md`.
Find out what failed before changing anything, and never weaken, skip or delete a check to get green.

## 1. Which check, on which commit

```
gh api repos/Bigblock0118/survival-game-name-tbd/pulls/<N> --jq '.head.sha, .draft, .mergeable_state'
gh api "repos/Bigblock0118/survival-game-name-tbd/commits/<sha>/check-runs?per_page=100" --jq '.check_runs[] | "\(.status) \(.conclusion) \(.name) \(.id) \(.details_url)"'
```

- A draft shows only `changes` and the lint: its smoke shards, walk and export run once it is marked ready (skill `ready-pull-request`).
- Required checks listed as "expected" with no run: the pull request is a draft, or the run hasn't started.
- `cancelled`: a newer push replaced the run, or a push and the ready mark raced. Push a new commit or re-run the cancelled run.

## 2. Read the failing job's log

The run's id is the number after `/actions/runs/` in the check's `details_url`.

```
gh api repos/Bigblock0118/survival-game-name-tbd/actions/runs/<run_id>/jobs --jq '.jobs[] | "\(.conclusion) \(.name) \(.id) \(.runner_name)"'
gh api repos/Bigblock0118/survival-game-name-tbd/actions/jobs/<job_id>/logs > /tmp/job.log
grep -n "FAIL\|FAILED\|SCRIPT ERROR\|Parse Error\|##\[error\]" /tmp/job.log | head -40
grep -n "passed, .* failed" /tmp/job.log
```

- A job with no log at all ended outside its steps: its reason is in the check run's annotations.
  ```
  gh api repos/Bigblock0118/survival-game-name-tbd/check-runs/<check_id>/annotations --jq '.[].message'
  ```
- In a smoke shard, a `FAIL` line is one check, and the `[step NAME: S s]` line after it names its step.
  "no script error in NAME" means a script error or an engine error from game code happened during that step: the error's own lines are just above.

## 3. What kind of failure

| What the log shows | What it is | What to do |
|---|---|---|
| `FAIL` lines in a smoke shard | a check failed | reproduce it (step 4) |
| A parse error, or a class "not declared" | the branch doesn't load | fix the script; after merging main run `--import` again |
| `changes` fails with a key used twice | two JSON entries share a key | `python3 .github/scripts/data_keys.py` |
| `changes` fails on a question number or file | a number used twice, or numbered from another pull request | renumber from this pull request's number (skill `open-question`) |
| `changes` fails on the save version | main reached the number first | merge main and take the next (skill `bump-save-version`) |
| `changes` fails on a broken link | a Markdown link points at a file or heading that isn't there | `python3 .github/scripts/doc_links.py` |
| `changes` fails with "API rate limit exceeded" | the repository's hourly allowance ran out | wait for the hour to turn, then re-run |
| The generation fingerprint differs | the branch changes what the seed generates | skill `bump-save-version` |
| The target hints golden differs | a hint's text changed | rewrite the golden file if it was meant, and read its diff |
| The walk check fails on frames over 100 or 300 ms | a long frame, or a slow runner | one re-run; if it fails again it is real: read the frame's biggest parts |
| A timing check fails ("takes N us", "median") | a busy machine, or slower code | compare with `origin/main` on the same machine |
| "The self-hosted runner lost communication", or a crash before the first step | the runner, not the branch | re-run the failed jobs |
| `gdlint (changed files)` | a problem the branch adds | `python3 tools/lint/gdlint_changed.py` |
| The Windows export fails on a missing file | a new data file the preset leaves out | name it in `export_presets.cfg` |

## 4. Reproduce it

Run only what failed, on the pull request's head with `origin/main` merged in (skill `run-tests` for the tools):

```
godot --headless --path . --import
godot --headless --path . -s res://tests/smoke_test.gd -- --only=<step>
godot --headless --path . -s res://tests/smoke_test.gd -- --shard=<I>/4
```

- Passes alone but fails in its shard: an earlier step of that shard left something behind (the clock, a thing on the test site, the player's inventory). Run the shard and read what ran before it.
- Fails alone but passes in its shard: the step leans on an earlier step. It must set up what it needs itself.
- Fails on `origin/main` too, the same way: the branch didn't cause it. Say so in the pull request, and fix it in its own pull request if nobody has.

## 5. Fix, or re-run

- A real failure is fixed on the pull request's branch; when the mechanic changed on purpose, update its checks in the same branch and say so in the pull request.
- A failure of the runner or of timing gets one re-run of the failed jobs, where your instructions allow one:
  ```
  gh api -X POST repos/Bigblock0118/survival-game-name-tbd/actions/runs/<run_id>/rerun-failed-jobs
  ```
  A second failure the same way is treated as real.
- A run on `main` that waits for hours behind Block's PC after `PC_RUNNER` was switched off holds every later run: tell the person, who can cancel it.
- Say in the pull request what failed, why, and what was done.
