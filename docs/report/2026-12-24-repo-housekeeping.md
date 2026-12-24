# Repository housekeeping (2026-12-24)

Asked for by Block (2026-12-24), from rows 23 and 34 of the ways-to-improve review.

## What changed

- `.gitignore` now ignores `__pycache__/` and `*.pyc`, so running a tool or CI script and then staging everything no longer picks up Python's cache files.
- Removed from main: `actionlint_py-1.7.12.25.tar.gz` at the top level (a tool archive committed by accident with a CI change; nothing reads it) and the one cache file no open pull request changes (`.github/scripts/__pycache__/pr_overlap.cpython-313.pyc`).
- Pull request bodies get a `Model:` line (`.github/pull_request_template.md`, "Mark your work" in `CLAUDE.md`, `AGENTS.md`, `CONVENTIONS.md`).

## Still to do

- Eleven cache files stay tracked for now, because open pull requests change them and removing them on main would give each of those a conflict: the files under `tools/guide/__pycache__/` and `tools/items/__pycache__/mill_art.cpython-313.pyc` (pull request 556) and `tools/items/__pycache__/voxel_icons.cpython-313.pyc` (pull request 743).
  Remove them with `git rm --cached` once those two have merged or closed.
- Pull requests 743, 776, 797 and 807 add new cache files (`moor_art`, `sea_life_art`); a file a branch already tracks is not stopped by `.gitignore`, so those arrive on main with them and go in the same later cleanup.
