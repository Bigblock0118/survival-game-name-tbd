# Preview tools, a save and stack rule and two skills

Asked for by Block (2026-12-28), from an audit of the agent setup.
Pull request 1153; plan lines in [agent tools](../roadmap/agent-tools.md).
Nothing here changes the game.

## Built

- `tools/lookdev/lookdev.tscn`: a look-check stage with no world generation.
- `tools/pictures/tile_sheet.py`: block textures at 1 m, 10 m and 40 m, or a flat preview of a picture that isn't wired in.
- `tools/animation/motion_strip.gd`: a six-frame sheet of a motion, first person and third.
- `.claude/rules/state-and-saves.md`.
- Skills `add-recipe-or-craft` and `add-motion`, and an updated `art-preview`.

## To keep true

- The rule names `StackState` and `CarriedStacks` (pull request 1141) and `LoadReset` and `RequestCheck` (the save and co-op fixes from the outside review) as "where it exists"; drop those words once they are on main.
- `add-motion` names "impact_feel" and "snap" from branch `claude/project-thread-lga64w` the same way.
- `tools/lookdev/lookdev.gd` sets the lights up itself, so a change to how `main.gd` lights the world may need the same change there.
