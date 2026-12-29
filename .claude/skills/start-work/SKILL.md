---
name: start-work
description: Start a session or a new task in this repository. Use before building anything, to branch from current main, check open pull requests for overlap, and claim the work with a draft pull request.
---

# Start work

The rule is "Start of every session, and of every new task in a long session" in `CLAUDE.md`.
These are its steps in order.

1. Bring the copy up to date.
   ```
   git fetch origin
   git status --short
   ```
   A copy with uncommitted changes, or on another agent's branch, is left as it is and reported to the person.
   Never stash, reset, rebase or force-push to get there.
2. Read your open asks (issues labelled `agent:claude`) and `STATUS.md` as it is on `origin/main`.
   ```
   gh api 'repos/Bigblock0118/survival-game-name-tbd/issues?labels=agent:claude&state=open' --jq '.[] | "#\(.number) \(.title)"'
   git show origin/main:STATUS.md
   ```
3. Check what is already open on the files you expect to change.
   ```
   python3 .github/scripts/pr_overlap.py --paths <files or folders/>
   gh api 'repos/Bigblock0118/survival-game-name-tbd/pulls?state=open&per_page=100' --jq '.[] | "\(.number) \(.head.ref) \(.title)"'
   ```
   If an open pull request already does the work, build on it after it merges or ask the person.
   If one of your own open pull requests is on the same system or theme, add commits to it instead of opening another.
4. For Block's work, read the open tasks on the vault board.
   For Kyle's work, pull `../stone-and-embers-vault`, read its `START-HERE-FOR-KYLE.md`, and ask Kyle what his other sessions are on.
5. Start the branch from main, never from another open branch.
   ```
   git switch -c <claude|codex|copilot>/<topic> origin/main
   ```
6. Read the system's file in `docs/design/` and its plan file in `docs/roadmap/` before changing it.
   A session with the code graph connector asks it who calls the functions it will change ("The code graph" in `CLAUDE.md`).
7. Claim the work within the first half hour: commit the plan file's line, push, and open a draft pull request.
   Its body follows `.github/pull_request_template.md`: `Agent:`, `Owner:`, `Based on:`, `Model:`, then the four headings.
   New questions take their numbers from this pull request's number (skill `open-question`).

Before the pull request is marked ready: merge `origin/main` in, change its own status lines to how they read once merged, run the tests (skill `run-tests`), and name the commit tested in the description.
Push first, and mark it ready a moment later, not in the same moment.
