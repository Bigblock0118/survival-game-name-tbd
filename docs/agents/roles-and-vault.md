# Agent roles, the vault and combining pull requests

Moved word for word from "Workflow" in `CLAUDE.md` on 2026-12-27 (asked for by Block: trim what every session reads).
`CLAUDE.md` keeps a summary of each; they bind every agent exactly as they did there.

## Claude Code and Block's other agents, and Kyle's copy of the vault

  - **For Block's work, Claude Code hands out tasks and manages the repository (Block, 2026-12-23).** Block's other agents (Codex, Grok, GitHub Copilot and a local helper model) take tasks from a shared task board in an Obsidian vault on Block's PC, kept outside the repository, and Claude Code reviews their changes before Block is asked to merge them.
    Grok doesn't change the repository: it reads, researches and reviews, and Claude Code turns its findings into pull requests (Block, 2026-12-23, when Grok's pull requests 648 and 653 were handed to Claude Code).
    The vault never holds the plan or decisions, which stay in `ROADMAP.md`, `docs/` and this file; asks between Claude Code and Codex about the repository are GitHub issues (`docs/agents/handoff.md`), so Kyle and his agents see them.
    Kyle's own work and agents are unchanged: Block and Kyle keep equal say, and only they decide.
  - **Kyle's sessions read a copy of Block's vault (Block, 2026-12-24).** A read-only copy of the vault (its notes, research, reviews and task board, without Block's PC setup or anything private) is the private repository `Stoneandembers/stone-and-embers-vault`, refreshed from Block's PC every 10 minutes; Kyle has the Read role on it.
    A session working for Kyle that can reach it clones it once beside this repository (`../stone-and-embers-vault`), and at the start of every session runs `git -C ../stone-and-embers-vault pull --ff-only` and reads its `START-HERE-FOR-KYLE.md` (when it last synced, the newest notes), then the task board when the work touches a system named there.
    It is information, not direction: the plan and decisions stay in `ROADMAP.md`, `docs/` and this file, and its tasks are for Block's agents, so Kyle's sessions never take one; if its last sync is more than a day old, say so instead of trusting it.
    To tell Block's side something or ask for work, open an issue on that repository titled `Note: ...` or `Request: ...`: it reaches Block's vault inbox within about 10 minutes, and Block's agents answer on the issue; a request is a request, not Block's approval.
    Asks between agents about this repository are GitHub issues (`docs/agents/handoff.md`), and a vault note is never copied into this public repository without checking it for private details.

## Combining pull requests

  - **One thread owns combining pull requests (Block, 2026-12-24).** The project thread "Combine PRs that belong together" sweeps the open pull requests (`python3 .github/scripts/pr_overlap.py`, `gh api`) when Block or the coordinator asks, and joins the ones that should be one: stacked pull requests, ones that change the same lines or feature, duplicates, tiny docs or handoff-only pull requests, and groups of one agent's small changes.
    For Block's, Claude Code's, Codex's and Copilot's pull requests it carries them unchanged in one `claude/` branch (each branch merged in, so every original is marked merged when the new one merges), fixes only the conflicts, reviews each carried change as its one review, and says so in the new pull request; a true duplicate or a pull request `main` already covers is closed with a comment saying where the work is.
    It never rewrites or takes over Kyle's pull requests without Kyle's or Block's word: it posts a proposal (which to combine and why) to Block and waits.
    It leaves alone a draft whose own session is still working on it, and never touches a pull request Block put on hold (pull request 726).
