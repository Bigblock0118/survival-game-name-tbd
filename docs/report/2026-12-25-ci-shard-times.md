# CI shard times measured after the rebalance

Follow-up to `docs/report/2026-12-25-ci-shard-balance.md` (pull request 864), for Block's "faster CI" choice from the tools review.
Docs only: no code, test or workflow changes.

## What changed

- `docs/roadmap/ci-speed.md`: the forecast of an 8 minute wait is replaced by what the first two runs on GitHub's runners showed, 12 to 13 minutes, with the step times of both and the import cache's first save.
- `docs/roadmap/agent-tools.md`: the "faster CI" line reads as it is on main.

## What was tried and dropped

After the first run (shard 4 the longest at 12 min 41 s) this branch moved the third `SHARD_STARTS` name to `remesh_typical_chunk_ms`, which puts 154 s of shard 4's steps at the end of shard 3.
Shard 3 passed that way in a cloud container (5,899 checks, 0 failed, 693 s).
The second run, on main, then had shard 3 as the longest (12 min 23 s) and shard 4 at 8 min 16 s, with the same steps nearly twice as slow on one runner as on another, so the move was taken back: by the mean of the two runs the three long shards are already level.

## Also found

No commit on `main` was tested between 2026-12-24 22:13 UTC and 2026-12-25 02:05 UTC.
One Smoke test run and one Windows export run on `main` had jobs queued for Block's PC when `PC_RUNNER` was switched off, and they kept waiting for it, so the eleven later pushes queued behind them and replaced each other.
Cancelling the two runs let the newest commit (8dd614ed) start on GitHub's runners, and it passed every job.
When the PC goes off with jobs already queued for it, cancel those runs as well as switching the variable.
