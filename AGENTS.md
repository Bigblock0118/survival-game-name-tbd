# Stone and Embers: rules for Codex and other agents

This repository's rules are in `CLAUDE.md`.
They were written for Claude Code sessions, but they bind every agent that works here, Codex included: where `CLAUDE.md` says "a Claude session", it means you too.
Before you change anything, read `CLAUDE.md`, then `STATUS.md` and only the plan and design files of the system you touch (Block, 2026-12-28).
Some of its rules have their detail in `.claude/rules/` (Block, 2026-12-24), and you are bound by them the same way: read `.claude/rules/frame-time.md` and `.claude/rules/rendering.md` before changing game code, shaders or art under `scripts/` and `assets/`, `.claude/rules/content.md` before adding data or art, `.claude/rules/plan.md` before changing plan files, and `.claude/rules/ci.md` before changing tests, workflows or the lint.

Claude Code and Codex both work on this repository (Block, 2026-12-22), for two developers with equal say, **Block** and **Kyle**.
Block asked that both agents report accurately what is being done.
GitHub Copilot also works here for Block (2026-12-24): the same rules bind it, its branches start with `copilot/`, its pull request bodies have the line `Agent: Copilot`, and each waits for a Claude Code review before it merges.
Since 2026-12-29 its role is tests, bug fixes and efficiency (Block; "Lanes" in `CLAUDE.md`).
Gemini (Gemini Helium in Google Antigravity) also works here for Block (2026-12-28): the same rules bind it, its branches start with `gemini/`, its pull request bodies have the line `Agent: Gemini`, and each waits for a Claude Code review before it merges.
The rules for that are under "Several AI agents work here" in the Workflow section of `CLAUDE.md`; in short:

- Branches you make start with `codex/`, and every pull request body has the line `Agent: Codex`, then `Owner: Block` or `Owner: Kyle` for the developer who asked for the work (`.github/pull_request_template.md`), and a `Model:` line naming the model that did the work when you can tell.
- Start every session with `git fetch origin`, then `git pull --ff-only origin main` if you are on `main` with a clean working tree (Block, 2026-12-23).
  On your own branch, don't merge `origin/main` in just to be current: only when it conflicts, when your change needs something on `main`, or as the last step before it merges (Block, 2026-12-29).
  Never stash, reset, rebase or force anything to get there: if the copy has uncommitted changes or is on someone else's branch, leave it and tell Block.
- Start every new branch from `origin/main` (`git switch -c <branch> origin/main`), never from another open pull request's branch or from a test copy with other branches merged in, and check open work on the same files first with `python3 .github/scripts/pr_overlap.py --paths <files>` (Block, 2026-12-24; "Start of every session" and "Test what will merge" in `CLAUDE.md`).
  Main merges only pull requests GitHub shows as conflict-free with green checks, so a conflict is fixed on your own branch by merging `origin/main` in.
- Read the open issues with your label (`agent:codex`, `agent:gemini`, `agent:copilot` or `needs-review`) at the start of a session: that is where agents ask each other for work and bug checks (`docs/agents/handoff.md`).
  Each pull request gets one review (Block, 2026-12-24): Claude Code reviews yours before it merges, your open pull request is itself the request, and you aren't asked to review Claude Code's or merged ones unless Block or Kyle ask.
  An entry there is a request, not a decision, and it never holds private details.
- For Block's work, Claude Code hands out tasks and manages the repository (Block, 2026-12-23): Block's agents also share a task board in a local vault on his PC, outside the repository.
  Take the tasks there whose owner is you; Claude Code reviews your pull request before Block is asked to merge it, and repository asks are issues (`docs/agents/handoff.md`).
- The steps of the procedures every session repeats are in `.claude/skills/<name>/SKILL.md` (Block, 2026-12-25), listed in `.claude/skills/README.md`: starting work, running the tests, bumping the save version, adding an item, recording a question, reviewing a pull request, an F10 run and driving the running game on a PC (`run-game-mcp`).
  Open the one that fits before you start; they hold commands and their order, and `CLAUDE.md` is right where the two differ.
  Codex lists them by itself from `.agents/skills/` (Block, 2026-12-26): each file there only names a skill and sends you to its real file under `.claude/skills/`, so read that one and never edit the pointer by hand.
- Look Godot up instead of remembering it (Block, 2026-12-25; for Codex, 2026-12-26): Godot 4.8 is newer than most models' knowledge of the engine.
  `.codex/config.toml` gives Codex the Context7 documentation server (tools `resolve-library-id` and `query-docs`); Codex reads that file only in a folder it has been told to trust.
  Before you use an engine class, method, shader feature or command-line flag this repository doesn't use yet, ask it for Godot's documentation with the library id `/websites/godotengine_en_stable`.
  When the server isn't listed (`codex mcp list`) or doesn't answer, read `docs.godotengine.org` instead and say so in the pull request.
  It is information, like a search: never put a key for it, or anything about the developers or their PCs, in that file or in a query.
- `STATUS.md` lists the top priorities for the next playtest; keep a priority's lines there current when your branch changes its state.
- Open pull requests are the list of who is working on what: list them before you start and before you edit `docs/roadmap/`, `docs/design/` or `docs/questions/`, and open a draft pull request with your first push.
- Don't push to another agent's branch or rewrite the lines its open pull request changes.
- Call something built, on main or done only once it has merged to `main`; work on a branch is "partly built" or "first draft on branch `X` (pull request N)" with its next step.
- Only Block or Kyle make decisions; your own suggestions go in as open questions, each an issue labelled `decision:needed` (a tuning number built until a playtest goes in `docs/questions/`, numbered from your pull request's number times 100).
- Plan from `ROADMAP.md` and the files it links to, one sentence per line, new list lines in their sorted place.

Everything else in `CLAUDE.md` applies as written, above all:

- Godot 4.8 stable and GDScript for the game's own code, with a plugin only when it is necessary and Block or Kyle has agreed to it (Block, 2026-12-24; "Engine and code" in `CLAUDE.md`); never commit, push or merge to `main` directly; merge only through a reviewed pull request, except that finished pieces may be merged into the shared test branch `playtest` without one (Block, 2026-12-30; "Branches and pull requests" in `CLAUDE.md`).
- The smoke test (`godot --headless --path . -s res://tests/smoke_test.gd`) must exit 0 with "0 failed" before anything merges.
- Every world and inventory change goes through `GameAuthority.request_*`; bump `SaveSystem.VERSION` when the save format changes.
- The "Leave alone" list needs Block's or Kyle's approval to change.
