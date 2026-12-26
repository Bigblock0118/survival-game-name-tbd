---
name: ready-pull-request
description: Take a draft pull request to ready for review and on to its merge. Use when a branch's work is finished, before marking it ready, and when a ready pull request conflicts, fails a check or waits for its merge.
---

# Ready a pull request

The rules are "Workflow" in `CLAUDE.md` and `.claude/rules/ci.md`; these are the steps in order.
A draft runs only the quick checks, so the full run starts when it is marked ready.

## Before marking it ready

1. Take main in, and fix any conflict on this branch, never on `main`.
   ```
   git fetch origin
   git merge origin/main
   ```
2. A branch that changes the save format or generation takes main's next save version now, as its last step (skill `bump-save-version`).
3. Change the branch's own status lines to how they read once it merges: "first draft on main (pull request N)", and the row in `ROADMAP.md`'s table only if the milestone's stage changes.
   Update the priority's lines in `STATUS.md` if this finishes or starts one.
4. Run the tests on that commit (skill `run-tests`): the four smoke shards, the boot test for UI or input, the walk test for work that can land in one frame, the lint and `data_keys.py`.
5. Write the description to `.github/pull_request_template.md`: `Agent:`, `Owner:`, `Based on:`, `Model:`, then what and why, the plan files changed, how it was tested with the commit named, and the next step.
6. Push. Then, a moment later and not in the same moment, mark it ready:
   ```
   gh pr ready <N>
   ```
   In a Claude cloud thread, where `gh pr` is refused: `gh api -X POST repos/Bigblock0118/survival-game-name-tbd/pulls/<N>/ccr/ready_for_review`.

## While it waits

- Read the "overlap report" comment after each push and act on it.
- Watch the full run. A red check is fixed on the branch; never weaken or skip a check to pass it.
- If required checks show as cancelled, the push and the ready mark raced: push a new commit or re-run the cancelled run.
- Don't merge main in again while it only waits: do it when it conflicts, when main changed something it depends on, or just before the merge.
- A Codex or Copilot pull request waits for its one Claude Code review (skill `review-agent-pr`); a Claude Code pull request is not sent for another unless Block or Kyle ask.

## The merge

- Only on Block's or Kyle's word, through the pull request, with GitHub showing it conflict-free and every required check green.
- Before merging one that bumps the save version, check that main's number hasn't moved since its last run:
  ```
  git fetch origin
  git show origin/main:scripts/save/save_system.gd | grep "const VERSION"
  ```
- After the merge, fix any line elsewhere that still calls the work a draft, in your next branch.
