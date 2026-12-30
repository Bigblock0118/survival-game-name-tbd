# Instructions for GitHub Copilot

This repository is Stone and Embers, a Godot 4.8 survival game written in GDScript.
The rules for every agent that works here are in `AGENTS.md` and `CLAUDE.md`; read both before you change anything, and follow them as written. They are not repeated here.

- Your role is tests, bug fixes and efficiency (Block, 2026-12-29; "Lanes" in `CLAUDE.md`). For a bug: reproduce it on `main`, find the root cause, write a test that fails because of it, make the smallest fix, and check the test passes and nothing else broke. Look for wasted time in tests and workflow, measure before changing anything, and never weaken, skip or remove a check. Don't build new features or make gameplay choices: report those as findings.
- Your branches start with `copilot/`, and every pull request body has the line `Agent: Copilot` and then `Owner: Block` or `Owner: Kyle`.
- A Claude Code session reviews your pull request before it merges. Leave the review to it, and don't push to a branch that another agent has open.
- Only Block or Kyle decide how the game works. Record a suggestion that needs their answer as a GitHub issue labelled `decision:needed`, not as a decision; only a comment Block or Kyle typed answers it (`.claude/rules/plan.md`). Asks to another agent are issues labelled for it (`docs/agents/handoff.md`).
- Read game data through the snake_case accessor functions on `GameData` (for example `GameData.items()` and `GameData.conditions_of(...)`), as `CLAUDE.md` describes, rather than parsing `data/*.json` again in your own code.
- Before you mark a pull request ready, run the smoke test: `godot --headless --path . -s res://tests/smoke_test.gd` must end with "0 failed". The setup steps in `.github/workflows/copilot-setup-steps.yml` install Godot 4.8 and gdtoolkit for this.
