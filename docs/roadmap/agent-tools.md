# Agent tools: skills, the code graph, session hooks and the cloud environment

Block asked on 2026-12-24 for a review of everything built so far and of the skills, add-ons and other tools that could help.
The review found more to gain from tools the project already has, and from Claude Code features the repository did not use, than from anything new: the repository had no skills, no hooks and no cloud setup script, and the connected code graph had barely been called.
It ranked six proposals, and Block chose the first four on a card on 2026-12-25 ("The recommended four").
Nothing here changes the game, and the rules for how to work stay in `CLAUDE.md`.

## Chosen by Block (2026-12-25)

- **Repository skills.** The procedures every session repeats become skills in `.claude/skills/`, one folder each, so a session loads the steps when it needs them.
  First draft on branch `claude/project-thread-zpo2q4`; next step: write the skills and mark the pull request ready.
- **The code graph in build threads.** A session that has the Graphify connector asks it for callers, impact and linked tests before it changes a function other systems call.
  First draft on the same branch.
- **Hooks for sessions on a PC.** A session on a developer's PC fetches and reports how far its copy is behind when it starts, and has Godot check a GDScript file after an edit.
  It runs on both developers' PCs, so it waits for Kyle's agreement: not started, it gets its own draft pull request.
- **A cloud environment with Godot 4.8 and gdlint.** Cloud threads start with the tools the tests need instead of downloading them each time.
  This is a setting of Block's Claude account, not a file in the repository: not started.

## Not chosen yet

- Uploading playtest builds to itch.io with `butler` for testers outside the team: Block left it for later (same card).
- A Godot server for agents that can run the game and take screenshots, and a GDScript language server plugin: worth a trial on a PC first, nobody has asked for one.
