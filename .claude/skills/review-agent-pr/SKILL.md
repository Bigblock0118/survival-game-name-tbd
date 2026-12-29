---
name: review-agent-pr
description: Review a Codex or GitHub Copilot pull request before it merges, as its one review. Use when an open pull request has the line Agent Codex or Agent Copilot, or when Block or Kyle ask for a second look at any pull request.
---

# Review another agent's pull request

The rules are "One review before merge" in `docs/agents/handoff.md` (issue asks labelled `needs-review` are for questions and checks, not reviews) and "Several AI agents work here" in `CLAUDE.md`.
A review lists findings; it approves nothing and merges nothing.

## Read

```
gh api repos/Bigblock0118/survival-game-name-tbd/pulls/N --jq '.title, .body, .head.ref, .draft, .mergeable_state'
gh api 'repos/Bigblock0118/survival-game-name-tbd/pulls/N/files?per_page=100' --jq '.[] | "\(.status) \(.filename) +\(.additions) -\(.deletions)"'
git fetch origin <its branch> && git diff origin/main...FETCH_HEAD
```

Never push to the author's branch.
Leave alone a draft whose own session is still working on it.

## Check against the rules

- Status lines read as they will on `main`: nothing called built that has not merged.
- No decision made for Block or Kyle: suggestions are open questions (issues labelled `decision:needed`).
- World and inventory changes go through `GameAuthority.request_*`, with the logic in a helper.
- A new `request_*` has its `ReplicaAuthority` override and `FORWARDED` entry; UI reads the local player's id, never a literal `1`.
- Timing uses game time; state is keyed by id.
- Saved state changed: the version is main's next number, the golden file is rewritten, and the reason is in its description.
- Numbers the player sees go through `Units`.
- The typing patterns under "Engine and code": `:=` from a dictionary value, a typed array from a ternary, a static function named after a built-in method, `get_meta(key, null)`.
- Frame time and rendering: `.claude/rules/frame-time.md`, `.claude/rules/rendering.md`.
- New items come with their icon, look, guide page and smoke checks; nothing gives back more than went in.
- No private details: addresses, user names, home paths, unlisted links, keys.
- Nothing under "Leave alone" changed without Block's or Kyle's word.

## Look for bugs

- For each function the diff changes that other systems call, find the callers it did not update.
  A session with the code graph connector asks it for callers, impact and linked tests; confirm with `grep` on the pull request's own head, since the graph can be behind.
- Run the steps that cover the change on its head (skill `run-tests`, `--only=`).
- Read the checks' results; a red or missing check is a finding.

## Report

Post one comment on the pull request headed `Review by Claude Code`: findings first, most serious first, each with file and line and what would fix it, then what was checked and found fine, then the commit reviewed.
If there are none, say so and name what was run.
The author fixes, or answers why not.
Then tell the person which pull requests are reviewed and waiting for their word to merge.
