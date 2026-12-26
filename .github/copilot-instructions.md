# Instructions for GitHub Copilot

This repository is Stone and Embers, a Godot 4.8 survival game written in GDScript.
The rules for every agent that works here are in `AGENTS.md` and `CLAUDE.md`; read both before you change anything, and follow them as written. They are not repeated here.

- Your branches start with `copilot/`, and every pull request body has the line `Agent: Copilot` and then `Owner: Block` or `Owner: Kyle`.
- A Claude Code session reviews your pull request before it merges. Leave the review to it, and don't push to a branch that another agent has open.
- Only Block or Kyle decide how the game works. Record your suggestions as open questions in `docs/questions/`, not as decisions.
- Read game data through the snake_case accessor functions on `GameData` (for example `GameData.items()` and `GameData.conditions_of(...)`), as `CLAUDE.md` describes, rather than parsing `data/*.json` again in your own code.
- Before you mark a pull request ready, run the smoke test: `godot --headless --path . -s res://tests/smoke_test.gd` must end with "0 failed". The setup steps in `.github/workflows/copilot-setup-steps.yml` install Godot 4.8 and gdtoolkit for this.
