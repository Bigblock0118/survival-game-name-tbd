# Rules loaded where they apply: first step (2026-12-24)

Decided by Block (2026-12-24), from row 25 of the ways-to-improve review: "Now, the parts few branches edit".

## What changed

- `CLAUDE.md` went from 486 lines and about 12,200 words to 457 lines and about 11,000 words.
- The detail of three groups of rules moved word for word into `.claude/rules/`: `frame-time.md` (worker threads, keeping frames short), `rendering.md` (UI look, materials, draw calls, video memory) and `ci.md` (when CI runs, Block's PC, the walk job, the lint).
- Each file starts with a `paths` list, so Claude Code loads it when a session reads or edits a matching file (game scripts and tests; shaders and art; workflows, tests and the lint).
- Each bullet keeps its first line in `CLAUDE.md` with a link, so a rule's statement is still read by every session, and `AGENTS.md` sends Codex and Copilot to the three files.
- No rule was reworded, added or dropped, and "Leave alone" still covers the rules that came from "Engine and code".
- `docs/MOVED.md` lists what moved.

## Why only these

No open pull request edited these bullets when the move was made (checked against all 69 open pull requests' `CLAUDE.md` changes), so the move conflicts with none of them.
Pull request 804 edits the smoke suite bullet and pull request 825 adds a bullet after the Windows export one, so both stayed where they are.

## Still to do

- The "Current design" list is about 120 lines and the part most pull requests edit (22 open ones at the time), so it stays in `CLAUDE.md` until fewer are open; moving it then to an index under `docs/design/` is the larger saving.
- A path-scoped rule does not load when a file is changed only with a shell command, which is why each bullet's first line and link stay in `CLAUDE.md`.
- Procedures (the start-of-session steps, a save version bump, a new item with its art) could become skills later; not asked for yet.
