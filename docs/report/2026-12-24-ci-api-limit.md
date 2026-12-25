# CI and GitHub's API limit (2026-12-24)

From about 16:59 UTC on 2026-12-24 every pull request's Smoke test failed in its `changes` job with `gh: API rate limit exceeded for installation (HTTP 403)` at the step that reads whether the pull request is a draft.
The shards and the walk were then skipped and the `smoke` check went red, on pull requests 843 and others, with nothing wrong in their code.

## Cause

The repository's Actions token has an hourly allowance of GitHub API calls shared by every workflow run.
The overlap report (`pr-overlap.yml`, on every push) asked the API for the files of each open pull request in turn: with about 80 open, about 85 calls a push.
With many threads pushing in the same hour, that used up the allowance, and the Smoke test's two calls (changed files, draft state) were refused.

## Fix (Block chose it, 2026-12-24)

- `smoke-test.yml`: if the draft call is refused, the run uses the draft state it started with; if the files call is refused, git lists the changed files, the added files and the save version's diff from the merge commit against its first parent (the job checks out two commits deep for that).
- `pr_overlap.py --git` (used by `pr-overlap.yml`): one trees-only fetch of every open pull request's head and the branches they merge into, then git answers each one's files, commits and how far it is behind; the run makes about four API calls.

## Checks

- `pr_overlap.py --pr N` and `--pr N --git` give the same report for pull requests 843 and 761, and `--paths scripts/save/save_system.gd tests/golden/` gives the same list in both ways.
  For a stacked pull request (679, 689 commits behind its base) the git way counts 99 merges where the compare API, which lists only 250 commits, counted 56.
- The git fallback's file lists for pull request 843's merge commit match the API's (five files, one added).
- The workflows parse as YAML; the CI run on this pull request is the real test of both.
