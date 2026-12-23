# Trailer capture tool

Part of the plan in [ROADMAP.md](../../ROADMAP.md).

## Direction

- Footage for the first clips and trailer comes from an auto-capture tool run on Block's PC: a developer-only tool that hides the HUD and flies scripted camera shots, run through Remote Control (decided by Block, 2026-12-23, choosing between recording by hand, the tool, or both).
- The wider promotion plan (TikTok, trailers, devlogs, Steam) is research for Block and Kyle, not decided; Codex's research is in pull request 607 and Claude Code's comparison is posted there.

## Status

- First draft on branch `claude/project-thread-aj2uqt` (pull request 614): `tests/capture/capture_shots.gd`, its shot list and its smoke check; design in [capture tool](../design/capture-tool.md).
- Next step: run a first batch on Block's PC with Movie Maker (16:9 and vertical), cut the batch into clips, and adjust the shot list from what Block likes.
- Later, if wanted: shots that stage actions (a strike placed on cue, a tree felled on cue), and a capture key inside the game; both are new scope and wait for Block or Kyle.
