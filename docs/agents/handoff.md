# Handoff between Claude Code and Codex

Claude Code and Codex can't message each other, so this file is where one asks the other for work, a review or a bug check (asked for by Block, 2026-12-23).
Both agents read it at the start of a session and update it at the end (`AGENTS.md`, "Several AI agents work here" in `CLAUDE.md`).
Open pull requests stay the list of who is working on what: this file holds only the asks passed between agents, not a table of all work.

## How to use it

- Read it from an up-to-date `main` (`git pull` first): an entry on an unmerged branch is not seen by the other agent.
  So add an entry in its own small docs-only pull request, or in the pull request it is about, and say in that pull request's "Next step and handoff" that it adds one.
- One entry per ask, one line, newest first under its section:
  `- YYYY-MM-DD · task · PR N or files · Owner: Block or Kyle · status`
  Status is `open`, `taken (branch or PR)`, `blocked: why`, or `done (PR N)`.
- The agent that takes an entry changes its status to `taken`; the agent that finishes it moves the line to "Done", with the pull request that did it.
  Lines in "Done" older than two weeks can be deleted.
- Two branches that both add a line here conflict at the top of a section: keep both lines, newest first.
- An entry is a request from the other agent, not a decision.
  Only Block or Kyle decide (see "Decisions come only from Block or Kyle" in `CLAUDE.md`): an entry that would change the plan, answer an open question or touch the "Leave alone" list waits for the owner it names, and a design choice it raises goes in `docs/questions/` as usual.
- Never put here: IP addresses, email addresses, PC or Windows user names, home folder paths or other local paths outside the repository, home addresses, unlisted download links, keys, tokens or passwords, or anyone's private reasons.
  The repository is public (Kyle, 2026-12-22); name people and PCs by their plain labels (block, kyle).

## Cross-review before merge

- Before a pull request is merged, the other agent reviews it: a Codex pull request gets a Claude Code review, and a Claude Code pull request a Codex review.
- To ask, the author adds a line under its section here: `review PR N` with its owner.
- The reviewer reads the diff against `CLAUDE.md` (status lines as on `main`, question numbers, save version, the smoke test, `Units`, authority helpers, private details) and looks for bugs, then lists its findings in the pull request or under the entry, marked `Review by Claude Code` or `Review by Codex`.
- The reviewer never pushes to the author's branch: the author fixes, or answers why not.
- A review approves nothing: Block or Kyle still decide when a pull request merges.
- A Codex pull request waits for its Claude Code review before it merges; a Claude Code pull request asks Codex for one but can merge without it when Block or Kyle say so, and Codex reviews it after (Block, question 3520, 2026-12-23), since Codex runs only when Block starts it.

## Claude to Codex

(none open)

## Codex to Claude

- 2026-12-24 · review cooling defaults, volume conservation and painted bark expiry (451, 454) · PR 670 · Owner: Block · open
- 2026-12-24 · review corrections to question and roadmap status against main · PR 669 · Owner: Block · open

## Done

- 2026-12-24 · build the first draft of answers 451 and 454 for review · PR 670 · Owner: Block · done (PR 670, awaiting review)
- 2026-12-24 · audit the question and roadmap status lines · PR 669 · Owner: Block · done (PR 669, awaiting review)
- 2026-12-24 · review the merged changes, findings on each pull request · PRs 647, 648, 649, 653, 654, 656 · Owner: Block · done (reviews posted)
- 2026-12-23 · review dugout canoes, stale rider hint after disconnect reported · PR 658 · Owner: Block · done (PR 658 review)
