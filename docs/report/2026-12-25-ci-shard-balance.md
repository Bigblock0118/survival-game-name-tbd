# CI: smoke shards rebalanced, the import kept between runs

Asked for by Block (2026-12-25): he chose "Small fixes and faster CI" on a card, from the tools review he asked for on 2026-12-24.
Branch `claude/ci-shard-balance-1798158813`, pull request 864.
Plan: `docs/roadmap/ci-speed.md`.

## What changed

- `tests/smoke_test.gd`: `SHARD_STARTS` is `smoke_sea`, `smoke_region_jobs`, `smoke_crucible` (was `smoke_regions`, `test_save_load`, `smoke_crucible`).
  The list of steps, their order and every check are the same; only the places where CI cuts the list into four shards moved.
- `.github/workflows/smoke-test.yml`: on GitHub's runners the four smoke shards and the two walk jobs restore the `.godot` import folder that main last saved (`actions/cache/restore`), then run the import as before.
  A run on `main` saves a new copy from shard 4 when a `.import` file was added, changed or removed.
  Jobs on Block's PC skip both steps.

## Why

In the last green run on main (commit 3f0e0f30), shard 2 took 946 s on a GitHub runner while the others took 167 to 447 s, so each ready pull request waited about 16 minutes for one job.
Shard 2 held all the sea and region steps: `smoke_sea` 233 s, `smoke_region_jobs` 197 s, `smoke_basins` 116 s and three more of about 50 s.
The import step took 62 to 79 s in every job on GitHub's runners.

## How it was tested

In a 4-core cloud container on main 965f333c, the shards run one after another:

| Shard | Before | After |
|---|---|---|
| 1 | 246 s, 2,437 passed | 437 s, 2,611 passed |
| 2 | 907 s, 1,085 passed | 511 s, 365 passed |
| 3 | 344 s, 2,511 passed | 535 s, 3,057 passed |
| 4 | 608 s, 4,961 passed | not run again: same steps, 608 s |

- Every run exited 0 with "0 failed" and no script error.
- Shards 1 to 3 pass 6,033 checks before and after, so no check was lost or run twice.
- `test_save_load` no longer starts a shard, and passes after `smoke_region_jobs` and the steps that follow it.
- The import: 89 s on a fresh checkout with no `.godot`, 15 s on a fresh checkout with a copied one, and a picture changed after that was imported again (`reimport | bark_panel.png` in the log).

Not tested here: the cache steps themselves, which only GitHub's runners can run.
A pull request's run finds no saved copy until a run on `main` has saved the first, so the first run to show the shorter import is the one after this merges.

## What is left

- Read the times of the first runs on `main` and of the next ready pull request, and correct the "about 8 minutes" in `docs/roadmap/ci-speed.md` if it is off.
- Shard 4 is now the longest (482 s of steps here); if it grows, cut it the same way.
- The repository's cache holds 10 GB; one import is about 320 MB, and GitHub drops the least recently used entries first.
