# Fewer conflicts from stale and stacked branches (2026-12-24)

Asked for by Block (2026-12-24): many merge conflicts, and some doubled work, came from sessions that built and tested on copies of the repository instead of on current `main`.
Branch `claude/project-thread-dsy12s`; docs and CI only, no game code.

## What the open pull requests showed (2026-12-24, about 07:20 UTC, main at `cfbfab78`)

- 63 pull requests were open: 35 of Kyle's and 28 of Block's (Claude Code and Codex).
- Kyle's open branches carried 129 merge commits that aren't on `main` (3.7 a branch), Block's 34 (1.2 a branch): time spent merging `main`, and each other, back in.
- Stacked branches: 638 carries 627; 659 carries 627 and 638; 683 carries 626; 731 is built on 722 (said so in its description).
  Each conflict in the branch below repeats in every branch on top of it.
- Shared lines: 12 open pull requests changed the save version line or the generation golden, 16 `CLAUDE.md`, 29 `tests/smoke_test.gd`; the sea alone had 9 open pull requests changing `scripts/world/sea.gd` or `docs/design/sea.md`.
- Where a look happened: 17 of Kyle's pull requests name his "test copy" or "all-PRs test copy", a copy with his open branches merged together, sometimes with single files patched in.
  Bugs found there were opened as new pull requests against `main` (for example 665 and 686), and one description says it wasn't known whether the copy had the part being approved (643).
  So what was looked at was neither `main` nor the pull request that merges.
- Early claims: several branches were pushed as a pull request hours after their first commit (683: about 5.5 hours; 659: about 3 hours; 661: about 2 hours), so the open pull request list didn't show the work while it was being done.
- Block reports that Kyle's sessions assumed Block's side merges without checking conflicts.
  It doesn't: GitHub refuses a pull request with conflicts, and Block's sessions merge only pull requests shown conflict-free with green checks, but no rule said so.

## Why the rules already there didn't stop it

- The session-start pull rule (pull request 637) brings a copy up to date at the start of a session, but said nothing about where a new branch starts: a long session, or a cloud thread, could branch from another open branch or from a combined test copy and still follow it.
- No rule said what a developer's look or playtest should be run on.
- "List the open pull requests before starting" meant reading about 60 titles; nothing listed which of them change the same files, and the draft pull request often came at the end of the work.
- The save version is one code line holding its whole history and the numbers "held by other open pull requests", so every pair of branches that change generation conflicts there (question 4600).

## What changed

- `CLAUDE.md` (Workflow): "Start of every session, and of every new task in a long session": five steps (branch from `origin/main`, never from another open branch or a test copy; check open work on the same files; the vault board for Block's work; claim with a draft pull request in the first half hour; read the handoff file).
  "Test what will merge": a look is on the pull request's own head with `origin/main` merged in; a bug found in a combined copy is checked on `main` first and fixed on the branch that caused it.
  "Main merges only conflict-free pull requests": says how Block's side merges, and that a conflict is fixed on the pull request's own branch.
- `AGENTS.md` and `CONVENTIONS.md`: the same rules, short.
- `.github/pull_request_template.md`: a `Based on:` line (origin/main, or stacked on PR N because ...) and "name the commit tested" under testing.
- `.github/scripts/pr_overlap.py` and `.github/workflows/pr-overlap.yml`: every pull request gets one comment, kept up to date on each push, saying how many pull requests have merged to main since the branch last took it in (a warning from 15), which open pull requests it is stacked on, which change the same files (shared index files counted apart), and which also take a save version.
  It never fails and is not a required check; one small job of about half a minute.
  Run it before starting: `python3 .github/scripts/pr_overlap.py --paths <files or folders/>` (through `gh api` in a cloud session, or with `GITHUB_TOKEN`).
- `docs/questions/q4600-branch-hygiene.md`: question 4600, how branches share save version numbers.

## How it was tested

- `pr_overlap.py --pr 714` (23 merges behind, four pull requests on the same files), `--pr 659` (stacked on 627 and 638 found), and `--paths scripts/world/sea.gd docs/design/sea.md scripts/save/save_system.gd` (9 pull requests on the sea files, 12 on the save version) against the live repository through `gh api`.
- The workflow's comment step runs for the first time on this pull request.

## What is left

- Kyle's agreement: the rules change how his sessions branch and where he looks at a change.
- Question 4600.
- Kyle's open stacked branches aren't touched here; each can be started again from `origin/main`, or kept stacked with the reason in its description, as Kyle chooses.
