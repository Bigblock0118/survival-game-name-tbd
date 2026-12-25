# Questions 3520 to 3529: Claude Code and Codex handoff

Raised while setting up `docs/agents/handoff.md` (asked for by Block, 2026-12-23): Claude Code and Codex hand each other work there and review each other's pull requests before they merge.

3520. **Should a merge wait for the other agent's review?**
      Claude Code threads can review at any time, but Codex runs only when Block starts it on his PC, and many pull requests (Kyle's among them) are written by Claude Code.
      Options: (a) **Codex pull requests wait for a Claude Code review; Claude Code pull requests ask Codex for one but merge without it when Block or Kyle say so, and the review is done after** (recommended: nothing stalls while Codex isn't running, and Codex's work, which has left stale lines before, is always checked); (b) every pull request waits for the other agent's review; (c) reviews are asked for but never hold a merge.
      **Answered by Block (2026-12-23, on a card): (a), Codex pull requests wait for a Claude Code review; Claude Code pull requests ask Codex for one but merge without it when Block or Kyle say so.** Recorded in `docs/agents/handoff.md` and `CLAUDE.md` (pull request 633).
      **Changed by Block (2026-12-24, with the fixes from the project review): each pull request gets one review.** Codex and Copilot pull requests still wait for their Claude Code review; a Claude Code pull request is no longer sent to Codex unless Block or Kyle ask for a second look, and nobody reviews after a merge.
